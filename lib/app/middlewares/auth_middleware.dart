import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../data/models/referral.dart';
import '../data/repositories/task_repository.dart';
import '../data/services/auth_service.dart';
import '../data/services/settings_service.dart';
import '../routes/app_pages.dart';

/// Protects pages that need a signed-in user.
class AuthMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    return Get.find<AuthService>().isLoggedIn
        ? null
        : const RouteSettings(name: Routes.login);
  }
}

/// Keeps signed-in users away from the login page.
class GuestMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    return Get.find<AuthService>().isLoggedIn
        ? const RouteSettings(name: Routes.home)
        : null;
  }
}

/// `/invite?ref=CODE`: an invite link opened while the app runs (or a deep
/// link into the Android app). Keeps the code and starts the normal flow.
class InviteLinkMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final code = Referrals.parse(route);
    if (code != null) Get.find<SettingsService>().pendingInviteCode = code;
    return const RouteSettings(name: Routes.splash);
  }
}

/// Sends links to games that don't exist back to Home, so the game page
/// always has a game.
class GameExistsMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final segments = Uri.parse(route ?? '').pathSegments;
    final id = segments.isEmpty ? '' : segments.last;
    return Get.find<TaskRepository>().gameById(id) == null
        ? const RouteSettings(name: Routes.home)
        : null;
  }
}
