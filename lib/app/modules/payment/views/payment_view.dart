import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/logo_mark.dart';
import '../../../data/services/payment_api.dart';
import '../controllers/payment_controller.dart';

/// The checkout: who is paid and how much, the QR code with its countdown,
/// and the payment's status.
class PaymentView extends GetView<PaymentController> {
  const PaymentView({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Leaving goes through the controller, which asks first when an unpaid
      // QR code is showing.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.onBack();
      },
      child: _page(),
    );
  }

  Widget _page() {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'pay.checkout'.tr,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _Summary(controller: controller),
              const SizedBox(height: 12),
              _Card(
                child: Obx(() {
                  if (controller.paid.value) {
                    return _Paid(controller: controller);
                  }
                  if (controller.loading.value) {
                    return const SizedBox(
                      height: 320,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final order = controller.order.value;
                  if (order == null) {
                    return _Failed(
                      message: controller.expired.value
                          ? 'pay.expired'.tr
                          : _failureText(controller.failure.value),
                      onRetry: controller.loadQr,
                    );
                  }
                  return _Pay(controller: controller, order: order);
                }),
              ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.05),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'pay.footer'.tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who is paid, for what, and how much.
class _Summary extends StatelessWidget {
  const _Summary({required this.controller});

  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    final plan = controller.plan;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const LogoMark(size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Testora Pro',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'pay.plan_line'.trParams({'name': plan.name}),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'pay.amount'.tr,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                formatRupees(controller.amountPaise),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The QR code, its countdown, the UPI app button and the order details.
class _Pay extends StatelessWidget {
  const _Pay({required this.controller, required this.order});

  final PaymentController controller;
  final PaymentOrder order;

  static const _apps = ['Google Pay', 'PhonePe', 'Paytm', 'BHIM'];

  @override
  Widget build(BuildContext context) {
    final color = Color(controller.plan.color);
    final payee = controller.payee;
    return Column(
      children: [
        Text(
          'pay.scan'.tr,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final app in _apps)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  app,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color, width: 2),
          ),
          child: QrImageView(
            data: order.upi,
            size: 216,
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
            semanticsLabel: 'pay.scan'.tr,
          ),
        ).animate().scale(
          begin: const Offset(0.9, 0.9),
          duration: 400.ms,
          curve: Curves.easeOutBack,
        ),
        const SizedBox(height: 14),
        Obx(() {
          final left = controller.secondsLeft.value;
          final total = order.validFor.inSeconds;
          return Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: total <= 0 ? 0 : (left / total).clamp(0, 1),
                  minHeight: 6,
                  color: left <= 30 ? AppColors.error : color,
                  backgroundColor: AppColors.border,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                left > 0
                    ? 'pay.expires_in'.trParams({'time': _clock(left)})
                    : 'pay.last_check'.tr,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: left <= 30 && left > 0
                      ? AppColors.error
                      : AppColors.textSecondary,
                ),
              ),
            ],
          );
        }),
        if (controller.canOpenUpiApp) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: controller.openUpiApp,
            style: FilledButton.styleFrom(
              backgroundColor: color,
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text('pay.open_app'.tr),
          ),
        ],
        const Divider(height: 28),
        if (payee != null) _Line(label: 'pay.paying_to'.tr, value: payee),
        _Line(
          label: 'pay.order_id'.tr,
          value: order.orderId,
          onCopy: controller.copyOrderId,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'pay.waiting'.tr,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'pay.waiting_body'.tr,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 161 → "2:41".
  static String _clock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

class _Paid extends StatelessWidget {
  const _Paid({required this.controller});

  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const CircleAvatar(
            radius: 40,
            backgroundColor: AppColors.primary,
            child: Icon(Icons.check_rounded, size: 52, color: Colors.white),
          ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
          const SizedBox(height: 16),
          Text(
            'pay.success'.tr,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            'pay.success_body'.trParams({
              'amount': formatRupees(controller.amountPaise),
              'name': controller.plan.name,
            }),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

String _failureText(PaymentFailureKind? kind) => switch (kind) {
  PaymentFailureKind.notSignedIn => 'pay.sign_in'.tr,
  PaymentFailureKind.rejected => 'pay.rejected'.tr,
  PaymentFailureKind.tooMany => 'pay.too_many'.tr,
  PaymentFailureKind.network => 'pay.offline'.tr,
  PaymentFailureKind.server || null => 'pay.failed'.tr,
};

class _Failed extends StatelessWidget {
  const _Failed({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Icon(
            Icons.qr_code_2_rounded,
            size: 64,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text('pay.retry'.tr),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// One detail, with a copy button when [onCopy] is given.
class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.onCopy});

  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (onCopy != null)
            IconButton(
              onPressed: onCopy,
              tooltip: 'refer.copy'.tr,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 16),
            ),
        ],
      ),
    );
  }
}
