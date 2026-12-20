import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Opens a game that is installed on this phone (Android only; see
/// `MainActivity.kt`).
abstract final class GameLauncher {
  static const _channel = MethodChannel('testora/games');

  /// Opens the game with this package name, e.g. "com.example.dragonkeep".
  /// False when it isn't installed, or when this isn't an Android phone.
  static Future<bool> open(String packageName) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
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
