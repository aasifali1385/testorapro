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

  /// The account ID every guest in the demo uses, so one known ID can be
  /// given access on the server. Change it with `--dart-define=DEMO_UID=...`.
  static const String demoUid = String.fromEnvironment(
    'DEMO_UID',
    defaultValue: 'testora-demo-guest',
  );

  /// The payment server: POST returns the QR code for a plan purchase.
  /// Change it with `--dart-define=PAYMENT_API=https://...`.
  static const String paymentApiUrl = String.fromEnvironment(
    'PAYMENT_API',
    defaultValue: 'https://bnx-trading-py.vercel.app/api/mojpay',
  );

  /// Where the website offers the Android app.
  static String get apkUrl =>
      _apkUrl.isNotEmpty ? _apkUrl : '$webUrl/testorapro.apk';
}
