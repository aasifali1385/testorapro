import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../controllers/payment_controller.dart';

class PaymentView extends GetView<PaymentController> {
  const PaymentView({super.key});

  @override
  Widget build(BuildContext context) {
    final plan = controller.plan;
    final color = Color(plan.color);
    final amount = formatRupees(controller.amountPaise);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'pay.title'.trParams({'name': plan.name}),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Step 1: pay.
          _Card(
            child: Column(
              children: [
                _StepTitle(number: 1, text: 'pay.scan'.tr),
                const SizedBox(height: 4),
                Text(
                  'pay.scan_body'.tr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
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
                    data: controller.payLink,
                    size: 210,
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
                FilledButton.icon(
                  onPressed: controller.openUpiApp,
                  style: FilledButton.styleFrom(
                    backgroundColor: color,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text('pay.open_app'.trParams({'amount': amount})),
                ),
                const Divider(height: 28),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'pay.details'.tr,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 4),
                _Detail(
                  label: 'pay.upi_id'.tr,
                  value: controller.upiId,
                  onCopy: controller.copy,
                ),
                _Detail(label: 'pay.payee'.tr, value: controller.payeeName),
                _Detail(
                  label: 'pay.amount'.tr,
                  value: amount,
                  copyValue: (controller.amountPaise / 100).toStringAsFixed(2),
                  onCopy: controller.copy,
                ),
                _Detail(
                  label: 'pay.note'.tr,
                  value: controller.note,
                  onCopy: controller.copy,
                ),
              ],
            ),
          ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.08),
          const SizedBox(height: 14),

          // Step 2: tell us the transaction ID.
          _Card(
            child: _UtrForm(controller: controller, color: color),
          ).animate(delay: 80.ms).fadeIn(duration: 300.ms).slideY(begin: 0.08),
          const SizedBox(height: 14),
          Text(
            AppConfig.isDemo ? 'pay.demo_note'.tr : 'pay.verify_note'.tr,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _UtrForm extends StatefulWidget {
  const _UtrForm({required this.controller, required this.color});

  final PaymentController controller;
  final Color color;

  @override
  State<_UtrForm> createState() => _UtrFormState();
}

class _UtrFormState extends State<_UtrForm> {
  final _formKey = GlobalKey<FormState>();
  final _utr = TextEditingController();

  @override
  void dispose() {
    _utr.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      widget.controller.submit(_utr.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StepTitle(number: 2, text: 'pay.after'.tr),
          const SizedBox(height: 4),
          Text(
            'pay.utr_help'.tr,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _utr,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12),
            ],
            validator: PaymentController.validateUtr,
            onFieldSubmitted: (_) => _submit(),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
            decoration: InputDecoration(
              labelText: 'pay.utr_label'.tr,
              hintText: 'pay.utr_hint'.tr,
              errorMaxLines: 2,
              prefixIcon: const Icon(Icons.receipt_long_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Obx(() {
            final busy = widget.controller.submitting.value;
            return ElevatedButton(
              onPressed: busy ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.color,
                foregroundColor: Colors.white,
              ),
              child: busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text('pay.submit'.tr),
            );
          }),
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

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: AppColors.primary,
          child: Text(
            '$number',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

/// One payment detail, with a copy button when [onCopy] is given.
class _Detail extends StatelessWidget {
  const _Detail({
    required this.label,
    required this.value,
    this.copyValue,
    this.onCopy,
  });

  final String label;
  final String value;

  /// What to copy, when it differs from what is shown.
  final String? copyValue;
  final Future<void> Function(String label, String value)? onCopy;

  @override
  Widget build(BuildContext context) {
    final onCopy = this.onCopy;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (onCopy != null)
            IconButton(
              onPressed: () => onCopy(label, copyValue ?? value),
              tooltip: 'refer.copy'.tr,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 18),
            ),
        ],
      ),
    );
  }
}
