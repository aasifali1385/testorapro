import 'dart:convert';

import 'package:http/http.dart' as http;

/// One order on the payment server (see `server/mojpay.py`).
class PaymentOrder {
  const PaymentOrder({
    required this.orderId,
    required this.upi,
    required this.expiresAt,
    this.validFor = const Duration(seconds: 180),
    this.pollSeconds = 10,
  });

  /// Used to ask whether the payment arrived.
  final String orderId;

  /// The `upi://pay?...` link to draw as a QR code.
  final String upi;

  /// The server stops accepting the QR code shortly after this.
  final DateTime expiresAt;

  /// How long the QR code was valid when it was made, for the countdown.
  final Duration validFor;

  /// How often the server wants to be asked about this order.
  final int pollSeconds;

  /// Reads the reply to "create an order". Null when it has no QR code.
  static PaymentOrder? fromJson(Map<String, dynamic> json, DateTime now) {
    final orderId = json['orderId'];
    final upi = json['upi'];
    if (orderId is! String || upi is! String || upi.isEmpty) return null;
    final secondsLeft = json['secondsLeft'];
    final pollSeconds = json['pollSeconds'];
    final validFor = Duration(seconds: secondsLeft is int ? secondsLeft : 180);
    return PaymentOrder(
      orderId: orderId,
      upi: upi,
      expiresAt: now.add(validFor),
      validFor: validFor,
      pollSeconds: pollSeconds is int && pollSeconds > 0 ? pollSeconds : 10,
    );
  }
}

enum OrderState { pending, paid, expired }

/// Why the QR code could not be loaded.
///
/// [notSignedIn] is a guest with no sign-in to send; [rejected] is a sign-in
/// the server would not accept; [tooMany] is too many unpaid orders at once.
enum PaymentFailureKind { notSignedIn, rejected, tooMany, network, server }

class PaymentFailure implements Exception {
  const PaymentFailure(this.kind, {this.code, this.detail});

  final PaymentFailureKind kind;

  /// The server's own error code, such as `too_soon`.
  final String? code;
  final String? detail;

  @override
  String toString() => 'PaymentFailure(${kind.name}, $code, $detail)';
}

abstract class PaymentApi {
  /// Asks the server for the QR code to pay [amountPaise] for a plan. An
  /// order for the same plan and amount that is still open is given again.
  Future<PaymentOrder> createOrder({
    required String planId,
    required int amountPaise,
  });

  /// Asks the server about the payment for [orderId]. Asking also makes the
  /// server look for new payments, for every order.
  Future<OrderState> orderState(String orderId);

  /// The order's state as the server saves it, sent again whenever it
  /// changes. It changes as soon as anyone's check finds the payment.
  Stream<OrderState> watchOrder(String orderId);

  /// Cancels an unpaid order. Returns [OrderState.paid] if the money had
  /// already arrived, in which case the order stays paid.
  Future<OrderState> cancelOrder(String orderId);
}

/// The MojPay endpoint: POST creates an order and returns its UPI link, and
/// GET `?orderId=` reports on it. Both need the player's Firebase ID token.
class MojpayApi implements PaymentApi {
  MojpayApi({
    required this.url,
    required this.idToken,
    this.orderDocument,
    http.Client? client,
    DateTime Function()? clock,
  }) : _client = client ?? http.Client(),
       _clock = clock ?? DateTime.now;

  final String url;
  final Future<String?> Function() idToken;

  /// The saved order (`orders/{orderId}` in Firestore) each time it changes;
  /// null while it doesn't exist. Without it, [watchOrder] sends nothing.
  final Stream<Map<String, dynamic>?> Function(String orderId)? orderDocument;
  final http.Client _client;
  final DateTime Function() _clock;

  static const _timeout = Duration(seconds: 30);

  /// A QR code with less time left than this is not shown again.
  static const _minTimeLeft = Duration(seconds: 30);

  // The server allows only a few unpaid orders per player, so opening the
  // page again reuses the order that is still open.
  PaymentOrder? _open;
  String? _openFor;

  @override
  Future<PaymentOrder> createOrder({
    required String planId,
    required int amountPaise,
  }) async {
    final key = '$planId:$amountPaise';
    final open = _open;
    if (open != null &&
        _openFor == key &&
        open.expiresAt.difference(_clock()) > _minTimeLeft) {
      return open;
    }

    final json = await _send(
      (headers) => _client.post(
        Uri.parse(url),
        headers: {...headers, 'Content-Type': 'application/json'},
        body: jsonEncode({'amountPaise': amountPaise, 'productId': planId}),
      ),
    );
    final order = PaymentOrder.fromJson(json, _clock());
    if (order == null) {
      throw const PaymentFailure(
        PaymentFailureKind.server,
        detail: 'The reply has no QR code.',
      );
    }
    _open = order;
    _openFor = key;
    return order;
  }

  @override
  Future<OrderState> orderState(String orderId) async {
    final uri = Uri.parse(url).replace(queryParameters: {'orderId': orderId});
    final Map<String, dynamic> json;
    try {
      json = await _send((headers) => _client.get(uri, headers: headers));
    } on PaymentFailure catch (e) {
      // Asked sooner than the server allows: nothing new yet.
      if (e.code == 'too_soon') return OrderState.pending;
      rethrow;
    }
    final state = _stateIn(json);
    if (state != OrderState.pending) _forget(orderId);
    return state;
  }

  @override
  Stream<OrderState> watchOrder(String orderId) {
    final documents = orderDocument?.call(orderId);
    if (documents == null) return const Stream.empty();
    return documents
        .where((data) => data != null)
        .map((data) => _stateIn(data!))
        .distinct()
        .map((state) {
          if (state != OrderState.pending) _forget(orderId);
          return state;
        });
  }

  @override
  Future<OrderState> cancelOrder(String orderId) async {
    // Cancelled or not, this QR code is not shown again.
    _forget(orderId);
    final json = await _send(
      (headers) => _client.post(
        Uri.parse(url),
        headers: {...headers, 'Content-Type': 'application/json'},
        body: jsonEncode({'cancelOrderId': orderId}),
      ),
    );
    return _stateIn(json);
  }

  /// Cancelled orders count as expired: both are over without a payment.
  static OrderState _stateIn(Map<String, dynamic> json) =>
      switch (json['status']) {
        'paid' => OrderState.paid,
        'pending' => OrderState.pending,
        _ => OrderState.expired,
      };

  void _forget(String orderId) {
    if (_open?.orderId == orderId) {
      _open = null;
      _openFor = null;
    }
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function(Map<String, String> headers) request,
  ) async {
    final token = await idToken();
    if (token == null) {
      throw const PaymentFailure(PaymentFailureKind.notSignedIn);
    }
    final http.Response response;
    try {
      response = await request({'Authorization': 'Bearer $token'})
          .timeout(_timeout);
    } catch (e) {
      throw PaymentFailure(PaymentFailureKind.network, detail: '$e');
    }

    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      body = null;
    }
    final json = body is Map
        ? Map<String, dynamic>.from(body)
        : <String, dynamic>{};
    if (response.statusCode < 400 && json['ok'] != false) return json;

    final code = json['error'] is String ? json['error'] as String : null;
    throw PaymentFailure(
      switch (response.statusCode) {
        401 => PaymentFailureKind.rejected,
        429 when code == 'too_many_open_orders' => PaymentFailureKind.tooMany,
        _ => PaymentFailureKind.server,
      },
      code: code,
      detail: '${response.statusCode} ${json['message'] ?? ''}'.trim(),
    );
  }
}
