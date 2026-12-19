import 'package:flutter/foundation.dart';

/// Build-time switches.
abstract final class AppConfig {
  /// Demo build: simulated games and payouts, guest sign-in, demo tools.
  /// Build the real app with `--dart-define=DEMO=false` once a server-backed
  /// TaskRepository exists.
  static const bool isDemo = bool.fromEnvironment('DEMO', defaultValue: true);

  static const String _webUrl = String.fromEnvironment('WEB_URL');
  static const String _apkUrl = String.fromEnvironment('APK_URL');

  /// The website that hosts the web app and the APK, without a trailing
  /// slash. Set it with `--dart-define=WEB_URL=https://...` for the APK. The
  /// web app falls back to the address it was opened from.
  static String get webUrl {
    if (_webUrl.isNotEmpty) return _webUrl;
    if (kIsWeb) return Uri.base.origin;
    return 'https://testorapro.web.app';
  }

  /// The UPI ID that plan payments go to, and the name shown for it. Set
  /// them for a real build with `--dart-define=UPI_ID=...` and
  /// `--dart-define=UPI_NAME=...`. The default is a placeholder that can't
  /// receive money.
  static const String upiId = String.fromEnvironment(
    'UPI_ID',
    defaultValue: 'testorapro@upi',
  );
  static const String upiPayeeName = String.fromEnvironment(
    'UPI_NAME',
    defaultValue: 'Testora Pro',
  );

  /// Where the website offers the Android app.
  static String get apkUrl =>
      _apkUrl.isNotEmpty ? _apkUrl : '$webUrl/testorapro.apk';
}
