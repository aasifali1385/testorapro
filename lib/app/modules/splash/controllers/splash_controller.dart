import 'package:get/get.dart';

import '../../../data/services/auth_service.dart';
import '../../../data/services/settings_service.dart';
import '../../../routes/app_pages.dart';

class SplashController extends GetxController {
  final AuthService _auth = Get.find<AuthService>();
  final SettingsService _settings = Get.find<SettingsService>();

  @override
  void onReady() {
    super.onReady();
    _decideRoute();
  }

  Future<void> _decideRoute() async {
    // Lets the logo animation finish. Add startup checks here later
    // (force update, maintenance mode, remote config).
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (!_settings.onboardingDone) {
      Get.offAllNamed(Routes.onboarding);
    } else {
      Get.offAllNamed(_auth.isLoggedIn ? Routes.home : Routes.login);
    }
  }
}
