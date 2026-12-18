import 'dart:ui';

import '../../config/app_config.dart';
import '../../data/models/referral.dart';

/// Invite links, and reading an invite code from the link that opened the
/// app.
///
/// One link works everywhere: `https://<site>/invite?ref=CODE`.
/// - In a browser it opens the web app, which reads `ref`.
/// - On a phone with the APK installed, Android can open it in the app
///   (Android App Link, see README) and the route `/invite?ref=CODE` arrives.
/// - The website's "Open in app" button uses `testorapro://open/invite?ref=CODE`,
///   which works without App Link setup.
abstract final class InviteLink {
  static String web(String code) => '${AppConfig.webUrl}/invite?ref=$code';

  static String app(String code) => 'testorapro://open/invite?ref=$code';

  /// The code in the address or deep link the app was opened with, if any.
  static String? fromLaunch() =>
      Referrals.parse(_query(Uri.base.toString())) ??
      Referrals.parse(_query(PlatformDispatcher.instance.defaultRouteName));

  /// Only links with `ref=` count, so a plain address never looks like a code.
  static String? _query(String text) => text.contains('ref=') ? text : null;
}
