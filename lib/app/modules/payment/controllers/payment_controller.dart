import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../config/app_config.dart';
import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/upi.dart';
import '../../../data/models/plan.dart';
import '../../../routes/app_pages.dart';

/// Paying for one plan by UPI: show the QR code and details, then take the
/// transaction ID the player got from their UPI app.
class PaymentController extends GetxController with WatchesProgress {
  PaymentController(this.plan);

  final Plan plan;

  final RxBool submitting = false.obs;

  int get amountPaise => plan.priceOn(now);

  String get upiId => AppConfig.upiId;
  String get payeeName => AppConfig.upiPayeeName;

  /// Sent with the payment, so it can be matched to the player and plan.
  String get note => 'Testora ${plan.name} ${progress.value.referrals.myCode}';

  String get payLink => upiPayLink(
    upiId: upiId,
    payeeName: payeeName,
    amountPaise: amountPaise,
    note: note,
  );

  Future<void> copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    AppSnackbar.success('pay.copied'.trParams({'what': label}));
  }

  /// Opens the phone's UPI app with the amount and note filled in.
  Future<void> openUpiApp() async {
    try {
      final opened = await launchUrl(
        Uri.parse(payLink),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) AppSnackbar.info('pay.no_app'.tr);
    } catch (e) {
      debugPrint('No UPI app could open the payment: $e');
      AppSnackbar.info('pay.no_app'.tr);
    }
  }

  static String? validateUtr(String? value) =>
      parseUtr(value) == null ? 'pay.utr_invalid'.tr : null;

  /// Sends the transaction ID. Returns true when the plan is running.
  Future<bool> submit(String utrText) async {
    final utr = parseUtr(utrText);
    if (utr == null || submitting.value) return false;
    submitting.value = true;
    try {
      await repository.joinPlan(plan, paymentRef: utr);
      syncProgress();
      _leave();
      AppSnackbar.success(
        'plan.joined_body'.trParams({
          'date': formatDate(progress.value.membership!.lastDay),
        }),
        title: 'plan.joined_title'.trParams({'name': plan.name}),
      );
      return true;
    } catch (e, st) {
      debugPrint('Joining a plan failed: $e\n$st');
      AppSnackbar.error('common.try_again'.tr);
      return false;
    } finally {
      submitting.value = false;
    }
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
