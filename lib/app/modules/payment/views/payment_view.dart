import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/services/payment_api.dart';
import '../controllers/payment_controller.dart';

/// Shows only the QR code to pay for a plan.
class PaymentView extends GetView<PaymentController> {
  const PaymentView({super.key});

  static const double _qrSize = 240;

  @override
  Widget build(BuildContext context) {
    final plan = controller.plan;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'pay.title'.trParams({'name': plan.name}),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Obx(() {
            final order = controller.order.value;
            if (controller.loading.value) {
              return const CircularProgressIndicator();
            }
            if (order == null) {
              return _Failed(
                message: controller.expired.value
                    ? 'pay.expired'.tr
                    : _failureText(controller.failure.value),
                onRetry: controller.loadQr,
              );
            }
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Color(plan.color), width: 2),
              ),
              child: QrImageView(
                data: order.upi,
                size: _qrSize,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                semanticsLabel: 'pay.scan'.tr,
              ),
            ).animate().scale(
              begin: const Offset(0.9, 0.9),
              duration: 400.ms,
              curve: Curves.easeOutBack,
            );
          }),
        ),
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
    return Column(
      mainAxisSize: MainAxisSize.min,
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
    );
  }
}
