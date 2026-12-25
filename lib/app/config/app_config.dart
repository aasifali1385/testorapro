import 'package:flutter/foundation.dart';

/// Build-time switches.
abstract final class AppConfig {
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

  /// The server (the `server` folder, on Vercel), without a trailing slash.
  /// Change it with `--dart-define=API_URL=https://.../api`.
  static const String _apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://testora-mu.vercel.app/api',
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
