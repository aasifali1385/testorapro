import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../config/app_config.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/invite_link.dart';
import '../../../core/widgets/invite_code_field.dart';
import '../../../data/models/referral.dart';
import '../../../data/repositories/task_repository.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/settings_service.dart';
import '../../../routes/app_pages.dart';

class LoginController extends GetxController {
  final AuthService _auth = Get.find<AuthService>();
  final SettingsService _settings = Get.find<SettingsService>();
  final TaskRepository _repository = Get.find<TaskRepository>();

  final RxBool isLoading = false.obs;

  /// The friend's invite code to sign up with, from a link or typed in.
  late final RxnString inviteCode = RxnString(_settings.pendingInviteCode);

  /// Signing up from the website: offer the Android app too.
  bool get showAppDownload => kIsWeb;

  Future<void> signInWithGoogle() async {
    if (isLoading.value) return;
    isLoading.value = true;
    try {
      final user = await _auth.signInWithGoogle();
      if (user == null) return; // User closed the account picker.
      Get.offAllNamed(Routes.home);
    } on AuthFailure catch (e) {
      AppSnackbar.error(e.message);
    } catch (e, st) {
      debugPrint('Sign-in failed: $e\n$st');
      AppSnackbar.error('login.failed'.tr);
    } finally {
      isLoading.value = false;
    }
  }

  /// DEMO: skip sign-in.
  void continueAsGuest() {
    _auth.continueAsGuest();
    Get.offAllNamed(Routes.home);
  }

  /// Keeps a typed or pasted code for after sign-in. Returns an error, or
  /// null when it was taken.
  Future<String?> setInviteCode(String text) async {
    final problem = _repository.progress.referrals.checkCode(
      text,
      _repository.now(),
    );
    if (problem != null) return codeProblemText(problem);
    final code = Referrals.parse(text)!;
    _settings.pendingInviteCode = code;
    inviteCode.value = code;
    return null;
  }

  void clearInviteCode() {
    _settings.pendingInviteCode = null;
    inviteCode.value = null;
  }

  /// Website → Android app. The browser can't hand the code to the app, so
  /// the invite link is copied first and pasted on the app's sign-in screen.
  Future<void> downloadApp() async {
    final code = inviteCode.value;
    if (code != null) {
      await Clipboard.setData(ClipboardData(text: InviteLink.web(code)));
      AppSnackbar.info('login.code_copied'.trParams({'code': code}));
    }
    await _open(AppConfig.apkUrl);
  }

  /// Already installed: hand the code straight to the app.
  Future<void> openInApp() async {
    final code = inviteCode.value;
    if (code != null) await _open(InviteLink.app(code));
  }

  Future<void> _open(String url) async {
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) AppSnackbar.error('common.try_again'.tr);
    } catch (e) {
      debugPrint('Could not open $url: $e');
      AppSnackbar.error('common.try_again'.tr);
    }
  }
}
