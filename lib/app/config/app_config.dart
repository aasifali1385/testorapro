import 'package:flutter/foundation.dart';

/// Build-time switches.
abstract final class AppConfig {
  /// Demo build: simulated games and payouts, guest sign-in, demo tools,
  /// everything saved on the device. Build it with `--dart-define=DEMO=true`.
  /// Without it, the app is the real one: games, progress and the wallet are
  /// on the server.
  static const bool isDemo = bool.fromEnvironment('DEMO');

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

  /// The server (the `server` folder, on Vercel), without a trailing slash.
  /// Change it with `--dart-define=API_URL=https://.../api`.
  static const String _apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://testorapro.vercel.app/api',
  );
  static const String _paymentApiUrl = String.fromEnvironment('PAYMENT_API');

  /// The payment endpoint: POST returns the QR code for a plan purchase.
  /// `--dart-define=PAYMENT_API=https://...` points it somewhere else.
  static String get paymentApiUrl =>
      _paymentApiUrl.isNotEmpty ? _paymentApiUrl : '$_apiUrl/mojpay';

  /// The wallet endpoint: check-in, claims, invite codes and withdrawals.
  static String get walletApiUrl => '$_apiUrl/wallet';

  /// Where the website offers the Android app.
  static String get apkUrl =>
      _apkUrl.isNotEmpty ? _apkUrl : '$webUrl/testorapro.apk';
}
