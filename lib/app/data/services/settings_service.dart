import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Small on-device settings, kept across restarts. Call [init] before use.
class SettingsService extends GetxService {
  final GetStorage _box = GetStorage();

  static const _onboardingKey = 'onboardingDone';
  static const _guestKey = 'guest';
  static const _localeKey = 'locale';
  static const _progressKey = 'demoProgress';
  static const _inviteKey = 'pendingInviteCode';
  static const _installedKey = 'installedGames';

  static const supportedLocales = [Locale('en', 'US'), Locale('hi', 'IN')];

  static Future<SettingsService> init() async {
    await GetStorage.init();
    return SettingsService();
  }

  bool get onboardingDone => _box.read<bool>(_onboardingKey) ?? false;
  set onboardingDone(bool value) => _box.write(_onboardingKey, value);

  bool get isGuest => _box.read<bool>(_guestKey) ?? false;
  set isGuest(bool value) => _box.write(_guestKey, value);

  /// Saved language, or English.
  Locale get locale {
    final code = _box.read<String>(_localeKey);
    return supportedLocales.firstWhere(
      (l) => l.languageCode == code,
      orElse: () => supportedLocales.first,
    );
  }

  Future<void> setLocale(Locale locale) async {
    await _box.write(_localeKey, locale.languageCode);
    await Get.updateLocale(locale);
  }

  /// An invite code picked up before sign-up (from a link or typed on the
  /// sign-in screen). Used once the player is signed in.
  String? get pendingInviteCode => _box.read<String>(_inviteKey);
  set pendingInviteCode(String? code) =>
      code == null ? _box.remove(_inviteKey) : _box.write(_inviteKey, code);

  /// IDs of the games that were opened from this phone, which is how the
  /// app knows they are installed. Kept on the phone only.
  Set<String> get installedGames => {
    ...?_box.read<List<dynamic>>(_installedKey)?.whereType<String>(),
  };

  void markGameInstalled(String gameId) =>
      _box.write(_installedKey, [...installedGames, gameId]);

  String? get demoProgress => _box.read<String>(_progressKey);
  void saveDemoProgress(String json) => _box.write(_progressKey, json);
}
