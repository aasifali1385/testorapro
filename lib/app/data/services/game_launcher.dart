import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/game_offer.dart';

/// Opens a game with the player's code for today, or its Play Store page when
/// the game isn't on the phone. The game sends the code to the server, which
/// is how the server knows who is playing (see docs/game-integration.md).
abstract final class GameLauncher {
  static const _channel = MethodChannel('testora/games');

  /// The link every game answers to. Only the game it is meant for gets it.
  static const _scheme = 'testoraplay';

  /// False when neither the game nor the store could be opened.
  static Future<bool> open(GameOffer game, String? code) async {
    final appId = game.appId;
    // Games are only on Android; elsewhere there is just the store page.
    if (appId != null &&
        code != null &&
        defaultTargetPlatform == TargetPlatform.android) {
      if (kIsWeb) {
        // The browser tries the game and then the store. In this tab, since
        // a new one would stay behind empty.
        return launchUrl(
          Uri.parse(webLink(appId, code, game.storeUrl)),
          webOnlyWindowName: '_self',
        );
      }
      if (await _openApp(appId, '$_scheme://play?code=$code')) return true;
    }
    return launchUrl(
      Uri.parse(game.storeUrl),
      mode: LaunchMode.externalApplication,
    );
  }

  /// Android app: see `MainActivity.kt`. False when the game isn't installed,
  /// or is too old to know the link.
  static Future<bool> _openApp(String appId, String link) async {
    try {
      return await _channel.invokeMethod<bool>('open', {
            'appId': appId,
            'link': link,
          }) ??
          false;
    } on PlatformException catch (e) {
      debugPrint('Opening $appId failed: $e');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Android browsers: opens the game, or [storeUrl] when it isn't installed.
  @visibleForTesting
  static String webLink(String appId, String code, String storeUrl) =>
      'intent://play?code=$code#Intent;scheme=$_scheme;package=$appId;'
      'S.browser_fallback_url=${Uri.encodeComponent(storeUrl)};end';
}
