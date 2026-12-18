import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../data/services/auth_service.dart';
import '../../../data/services/settings_service.dart';
import '../../../routes/app_pages.dart';

class OnboardingPage {
  const OnboardingPage(this.icon, this.color, this.titleKey, this.bodyKey);
  final IconData icon;
  final Color color;
  final String titleKey;
  final String bodyKey;
}

class OnboardingController extends GetxController {
  final SettingsService _settings = Get.find<SettingsService>();
  final AuthService _auth = Get.find<AuthService>();

  final PageController pageController = PageController();
  final RxInt page = 0.obs;

  static const pages = [
    OnboardingPage(
      Icons.sports_esports_rounded,
      Color(0xFF4D9DE0),
      'onboarding.discover.title',
      'onboarding.discover.body',
    ),
    OnboardingPage(
      Icons.emoji_events_rounded,
      Color(0xFFFFB300),
      'onboarding.goals.title',
      'onboarding.goals.body',
    ),
    OnboardingPage(
      Icons.account_balance_wallet_rounded,
      Color(0xFF1B8A5A),
      'onboarding.wallet.title',
      'onboarding.wallet.body',
    ),
  ];

  bool get isLast => page.value == pages.length - 1;

  void next() {
    if (isLast) {
      finish();
    } else {
      pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void finish() {
    _settings.onboardingDone = true;
    Get.offAllNamed(_auth.isLoggedIn ? Routes.home : Routes.login);
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}
