import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/game_offer.dart';

/// The install step of a game: finds out whether the game is on this phone
/// by opening it (Android; see `MainActivity.kt`).
abstract final class GameLauncher {
  static const _channel = MethodChannel('testora/games');

  /// True when [game] counts as installed from now on.
  ///
  /// - Android app: opens the game. False when it isn't installed.
  /// - Website: a web page can't see the phone's apps, so it opens the game's
  ///   store page and takes the player's word for it.
  static Future<bool> open(GameOffer game) async {
    if (kIsWeb) {
      final storeUrl = game.storeUrl;
      return storeUrl != null &&
          await launchUrl(
            Uri.parse(storeUrl),
            mode: LaunchMode.externalApplication,
          );
    }
    final packageName = game.packageName;
    if (packageName == null ||
        defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('open', {
            'package': packageName,
          }) ??
          false;
    } on PlatformException catch (e) {
      debugPrint('Opening $packageName failed: $e');
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
