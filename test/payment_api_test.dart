import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:testora/app/data/services/payment_api.dart';

/// The replies are the ones `server/mojpay.py` sends.
void main() {
  const url = 'https://pay.example/api/mojpay';
  var now = DateTime(2026, 12, 19, 12);

  setUp(() => now = DateTime(2026, 12, 19, 12));

  MojpayApi api(MockClientHandler handler, {String? token = 'token-1'}) =>
      MojpayApi(
        url: url,
        idToken: () async => token,
        client: MockClient(handler),
        clock: () => now,
      );

  http.Response created(String orderId) => http.Response(
    jsonEncode({
      'ok': true,
      'orderId': orderId,
      'status': 'pending',
      'amountPaise': 2450,
      'productId': 'starter',
      'secondsLeft': 180,
      'pollSeconds': 10,
      'upi': 'upi://pay?pa=shop@paytm&am=24.50&cu=INR&tr=$orderId',
    }),
    201,
  );

  http.Response problem(int status, String code) => http.Response(
    jsonEncode({'ok': false, 'error': code, 'message': 'No.'}),
    status,
  );

  Future<PaymentOrder> create(MojpayApi api) =>
      api.createOrder(planId: 'starter', amountPaise: 2450);

  Matcher fails(PaymentFailureKind kind) =>
      throwsA(isA<PaymentFailure>().having((e) => e.kind, 'kind', kind));

  test(
    'POSTs the amount with the sign-in token and reads the QR code',
    () async {
      late http.Request sent;
      final order = await create(
        api((request) async {
          sent = request;
          return created('ORD261219ABCDEFGHJK');
        }),
      );
      expect(sent.method, 'POST');
      expect(sent.url.toString(), url);
      expect(sent.headers['Authorization'], 'Bearer token-1');
      expect(jsonDecode(sent.body), {
        'amountPaise': 2450,
        'productId': 'starter',
      });
      expect(order.orderId, 'ORD261219ABCDEFGHJK');
      expect(order.upi, contains('tr=ORD261219ABCDEFGHJK'));
      expect(order.expiresAt, now.add(const Duration(seconds: 180)));
      expect(order.pollSeconds, 10);
    },
  );

  test('an open order is shown again until it is about to expire', () async {
    var posts = 0;
    final mojpay = api((request) async => created('ORD${++posts}AAAAAA'));
    final first = await create(mojpay);
    now = now.add(const Duration(seconds: 100));
    expect(await create(mojpay), same(first));
    // Another plan or amount is a different order.
    await mojpay.createOrder(planId: 'silver', amountPaise: 9900);
    expect(posts, 2);
    now = now.add(const Duration(seconds: 170));
    await mojpay.createOrder(planId: 'silver', amountPaise: 9900);
    expect(posts, 3);
  });

  test('errors are told apart', () {
    expect(
      create(api((_) async => created('ORD1AAAAAA'), token: null)),
      fails(PaymentFailureKind.notSignedIn),
    );
    expect(
      create(api((_) async => problem(401, 'not_signed_in'))),
      fails(PaymentFailureKind.rejected),
    );
    expect(
      create(api((_) async => problem(429, 'too_many_open_orders'))),
      fails(PaymentFailureKind.tooMany),
    );
    expect(
      create(api((_) async => problem(400, 'bad_amount'))),
      fails(PaymentFailureKind.server),
    );
    expect(
      create(api((_) async => http.Response('{"ok": true}', 201))),
      fails(PaymentFailureKind.server),
    );
    expect(
      create(api((_) async => throw http.ClientException('offline'))),
      fails(PaymentFailureKind.network),
    );
  });

  test('asks about an order and reads its status', () async {
    late Uri asked;
    var reply = http.Response('{"ok": true, "status": "pending"}', 200);
    final mojpay = api((request) async {
      if (request.method == 'POST') return created('ORD1AAAAAA');
      asked = request.url;
      return reply;
    });
    await create(mojpay);
    expect(await mojpay.orderState('ORD1AAAAAA'), OrderState.pending);
    expect(asked.queryParameters, {'orderId': 'ORD1AAAAAA'});

    // Asked sooner than the server allows.
    reply = problem(429, 'too_soon');
    expect(await mojpay.orderState('ORD1AAAAAA'), OrderState.pending);

    reply = problem(404, 'no_such_order');
    await expectLater(
      mojpay.orderState('ORD1AAAAAA'),
      fails(PaymentFailureKind.server),
    );

    reply = http.Response('{"ok": true, "status": "expired"}', 200);
    expect(await mojpay.orderState('ORD1AAAAAA'), OrderState.expired);

    reply = http.Response('{"ok": true, "status": "paid"}', 200);
    expect(await mojpay.orderState('ORD1AAAAAA'), OrderState.paid);
  });

  test('cancelling tells the server and drops the QR code', () async {
    final bodies = <Object?>[];
    var posts = 0;
    final mojpay = api((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      bodies.add(body);
      if (body.containsKey('cancelOrderId')) {
        return http.Response('{"ok": true, "status": "cancelled"}', 200);
      }
      return created('ORD${++posts}AAAAAA');
    });
    final first = await create(mojpay);
    expect(await mojpay.cancelOrder(first.orderId), OrderState.expired);
    expect(bodies.last, {'cancelOrderId': 'ORD1AAAAAA'});
    // The cancelled order is not shown again.
    expect((await create(mojpay)).orderId, 'ORD2AAAAAA');
  });

  test('the saved order is watched for its status', () async {
    final mojpay = MojpayApi(
      url: url,
      idToken: () async => 'token-1',
      orderDocument: (orderId) => Stream.fromIterable([
        null,
        {'status': 'pending'},
        {'status': 'pending', 'lastPolledAt': 1},
        {'status': 'paid'},
      ]),
    );
    expect(await mojpay.watchOrder('ORD1AAAAAA').toList(), [
      OrderState.pending,
      OrderState.paid,
    ]);
    // Without Firestore there is nothing to watch.
    expect(
      await api((_) async => created('ORD1AAAAAA')).watchOrder('X').toList(),
      isEmpty,
    );
  });
}
