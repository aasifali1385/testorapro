import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/date_format.dart';
import '../../../data/models/plan.dart';
import '../../../data/services/payment_api.dart';
import '../../../routes/app_pages.dart';

/// Paying for one plan: asks the payment server for a QR code, shows it, and
/// starts the plan once the server says the money arrived.
class PaymentController extends GetxController with WatchesProgress {
  PaymentController(this.plan, this._api);

  final Plan plan;
  final PaymentApi _api;

  /// The server marks an order expired this long after its QR code runs out,
  /// to give a last-second payment time to arrive.
  static const _expiryGrace = Duration(seconds: 30);

  final RxBool loading = true.obs;
  final Rxn<PaymentOrder> order = Rxn<PaymentOrder>();
  final Rxn<PaymentFailureKind> failure = Rxn<PaymentFailureKind>();

  /// The QR code ran out before a payment arrived.
  final RxBool expired = false.obs;

  Timer? _poll;
  bool _checking = false;
  bool _joined = false;

  int get amountPaise => plan.priceOn(now);

  @override
  void onInit() {
    super.onInit();
    loadQr();
  }

  @override
  void onClose() {
    _poll?.cancel();
    super.onClose();
  }

  /// Gets the QR code from the server.
  Future<void> loadQr() async {
    _poll?.cancel();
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
      // As often as the server asks (10 seconds).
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

  Future<void> _check() async {
    final current = order.value;
    if (current == null || _checking || _joined) return;
    _checking = true;
    try {
      final state = await _api.orderState(current.orderId);
      if (isClosed) return;
      switch (state) {
        case OrderState.paid:
          await _join(current.orderId);
        case OrderState.expired:
          _expire();
        case OrderState.pending:
          _expireIfOverdue(current);
      }
    } catch (e) {
      // A short network or server problem: the next check tries again.
      debugPrint('Checking the payment failed: $e');
      _expireIfOverdue(current);
    } finally {
      _checking = false;
    }
  }

  Future<void> _join(String orderId) async {
    _joined = true;
    _poll?.cancel();
    await repository.joinPlan(plan, paymentRef: orderId);
    syncProgress();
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
    _poll?.cancel();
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
