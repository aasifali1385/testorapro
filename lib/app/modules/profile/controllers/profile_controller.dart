import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../data/models/player_progress.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/settings_service.dart';
import '../../../routes/app_pages.dart';

class ProfileController extends GetxController with WatchesProgress {
  final AuthService _auth = Get.find<AuthService>();
  final SettingsService _settings = Get.find<SettingsService>();

  late final Rx<Locale> locale = (Get.locale ?? _settings.locale).obs;

  PlayerProgress get _p => progress.value;

  String get name => _auth.displayName;
  String? get email => _auth.currentUser?.email;
  String? get photoUrl => _auth.currentUser?.photoURL;
  String? get accountId => _auth.uid;

  Future<void> copyAccountId() async {
    final id = accountId;
    if (id == null) return;
    await Clipboard.setData(ClipboardData(text: id));
    AppSnackbar.success('profile.id_copied'.tr);
  }

  int get totalEarned => _p.totalEarned;
  int get goalsCompleted => _p.goalsCompleted;
  int get gamesPlayed => repository.games.where(_p.isInstalled).length;
  int get streak => _p.streakOn(now);

  void openRefer() => Get.toNamed(Routes.refer);

  void openPlans() => Get.toNamed(Routes.plans);

  Future<void> setLocale(Locale value) async {
    locale.value = value;
    await _settings.setLocale(value);
  }

  Future<void> signOut() => _auth.signOut();
}
