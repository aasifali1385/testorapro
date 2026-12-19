import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/date_format.dart';
import '../../../data/models/plan.dart';
import '../../../data/services/payment_api.dart';
import '../../../routes/app_pages.dart';
import '../views/leave_payment_dialog.dart';

/// The checkout for one plan: asks the payment server for a QR code, shows
/// it with a countdown, and starts the plan once the server says the money
/// arrived.
class PaymentController extends GetxController
    with WatchesProgress, WidgetsBindingObserver {
  PaymentController(this.plan, this._api);

  final Plan plan;
  final PaymentApi _api;

  /// The server marks an order expired this long after its QR code runs out,
  /// to give a last-second payment time to arrive.
  static const _expiryGrace = Duration(seconds: 30);

  /// How long the "payment received" screen stays before leaving.
  static const successPause = Duration(seconds: 2);

  final RxBool loading = true.obs;
  final Rxn<PaymentOrder> order = Rxn<PaymentOrder>();
  final Rxn<PaymentFailureKind> failure = Rxn<PaymentFailureKind>();

  /// The QR code ran out before a payment arrived.
  final RxBool expired = false.obs;

  /// The server has the money; the plan is starting.
  final RxBool paid = false.obs;

  /// Seconds until the QR code runs out.
  final RxInt secondsLeft = 0.obs;

  Timer? _poll;
  Timer? _tick;
  StreamSubscription<OrderState>? _watch;
  bool _checking = false;

  int get amountPaise => plan.priceOn(now);

  /// Who the UPI link pays, as the UPI app will show it.
  String? get payee {
    final link = order.value?.upi;
    if (link == null) return null;
    final name = Uri.tryParse(link)?.queryParameters['pn'];
    return name == null || name.isEmpty ? null : name;
  }

  /// Phones can hand the payment to a UPI app instead of scanning.
  bool get canOpenUpiApp =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    loadQr();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimers();
    super.onClose();
  }

  /// Back from the UPI app (or another tab): ask the server straight away
  /// instead of waiting for the next timed check.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  /// An unpaid QR code is showing, so leaving needs a decision.
  bool get hasOpenOrder => order.value != null && !paid.value;

  /// The back button: with an unpaid order, ask whether to cancel it or wait.
  Future<void> onBack() async {
    if (!hasOpenOrder) {
      _leave();
      return;
    }
    final cancel = await Get.dialog<bool>(LeavePaymentDialog(controller: this));
    if (cancel == true && !isClosed) await cancelTransaction();
  }

  /// Tells the server the order is cancelled, then leaves the page.
  Future<void> cancelTransaction() async {
    final current = order.value;
    if (current == null || paid.value) return;
    _stopTimers();
    try {
      final state = await _api.cancelOrder(current.orderId);
      if (isClosed) return;
      // The money arrived just before the cancel: the plan is bought.
      if (state == OrderState.paid) {
        await _join(current.orderId);
        return;
      }
    } catch (e) {
      // The order still runs out by itself on the server.
      debugPrint('Cancelling the order failed: $e');
      if (isClosed) return;
    }
    order.value = null;
    _leave();
    AppSnackbar.info('pay.cancelled'.tr);
  }

  void _stopTimers() {
    _poll?.cancel();
    _tick?.cancel();
    _watch?.cancel();
  }

  /// Gets the QR code from the server.
  Future<void> loadQr() async {
    _stopTimers();
    loading.value = true;
    failure.value = null;
    expired.value = false;
    order.value = null;
    try {
      final result = await _api.createOrder(
        planId: plan.id,
        amountPaise: amountPaise,
      );
      if (isClosed) return;
      order.value = result;
      _countDown(result);
      _tick = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _countDown(result),
      );
      // The saved order says when it is paid, the moment anyone's check
      // finds the payment.
      _watch = _api
          .watchOrder(result.orderId)
          .listen(
            (state) => _apply(state, result),
            onError: (Object e) => debugPrint('Watching the order failed: $e'),
          );
      // Asking the server makes it look for new payments, as often as it
      // allows (10 seconds). Its answer is also used, in case the watch fails.
      _poll = Timer.periodic(
        Duration(seconds: result.pollSeconds),
        (_) => _check(),
      );
    } on PaymentFailure catch (e) {
      debugPrint('Loading the payment QR code failed: $e');
      failure.value = e.kind;
    } catch (e, st) {
      debugPrint('Loading the payment QR code failed: $e\n$st');
      failure.value = PaymentFailureKind.server;
    } finally {
      loading.value = false;
    }
  }

  void _countDown(PaymentOrder current) {
    final left = current.expiresAt.difference(DateTime.now()).inSeconds;
    secondsLeft.value = left < 0 ? 0 : left;
  }

  Future<void> copyOrderId() async {
    final id = order.value?.orderId;
    if (id == null) return;
    await Clipboard.setData(ClipboardData(text: id));
    AppSnackbar.success('pay.copied'.tr);
  }

  /// Opens the phone's UPI app with the amount and order filled in.
  Future<void> openUpiApp() async {
    final link = order.value?.upi;
    if (link == null) return;
    try {
      final opened = await launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) AppSnackbar.info('pay.no_app'.tr);
    } catch (e) {
      debugPrint('No UPI app could open the payment: $e');
      AppSnackbar.info('pay.no_app'.tr);
    }
  }

  Future<void> _check() async {
    final current = order.value;
    if (current == null || _checking || paid.value) return;
    _checking = true;
    try {
      final state = await _api.orderState(current.orderId);
      if (isClosed) return;
      await _apply(state, current);
    } catch (e) {
      // A short network or server problem: the next check tries again.
      debugPrint('Checking the payment failed: $e');
      _expireIfOverdue(current);
    } finally {
      _checking = false;
    }
  }

  /// Acts on the order's state, from the watch or from the server's answer.
  Future<void> _apply(OrderState state, PaymentOrder current) async {
    if (isClosed || order.value?.orderId != current.orderId) return;
    switch (state) {
      case OrderState.paid:
        await _join(current.orderId);
      case OrderState.expired:
        _expire();
      case OrderState.pending:
        _expireIfOverdue(current);
    }
  }

  Future<void> _join(String orderId) async {
    if (paid.value) return;
    _stopTimers();
    paid.value = true;
    // Close the "cancel or wait" question if it is open.
    if (Get.isDialogOpen ?? false) Get.back<bool>(result: false);
    // The server saves the plan too; if that has already arrived, keep it.
    if (repository.progress.membership?.paymentRef != orderId) {
      try {
        await repository.joinPlan(plan, paymentRef: orderId);
      } catch (e) {
        debugPrint('Starting the plan here failed, the server has it: $e');
      }
    }
    syncProgress();
    // Let the "payment received" screen be seen.
    await Future<void>.delayed(successPause);
    if (isClosed) return;
    _leave();
    AppSnackbar.success(
      'plan.joined_body'.trParams({
        'date': formatDate(progress.value.membership!.lastDay),
      }),
      title: 'plan.joined_title'.trParams({'name': plan.name}),
    );
  }

  void _expireIfOverdue(PaymentOrder current) {
    if (DateTime.now().isAfter(current.expiresAt.add(_expiryGrace))) _expire();
  }

  void _expire() {
    _stopTimers();
    order.value = null;
    expired.value = true;
  }

  /// Back to the plans page, also when this page was opened from a link.
  void _leave() {
    if (Get.key.currentState?.canPop() ?? false) {
      Get.back<void>();
    } else {
      Get.offAllNamed(Routes.plans);
    }
  }
}
