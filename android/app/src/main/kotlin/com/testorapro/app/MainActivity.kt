package com.testorapro.app

import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // "Install from Play Store" first tries to open the game (see
        // lib/app/data/services/game_launcher.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "testora/games")
            .setMethodCallHandler { call, result ->
                if (call.method == "open") {
                    result.success(openGame(call.argument<String>("appId")))
                } else {
                    result.notImplemented()
                }
            }
    }

    /// Opens the app with this ID (from its Play Store link). False when it
    /// isn't installed. Works without listing the app under <queries>.
    private fun openGame(appId: String?): Boolean {
        if (appId.isNullOrBlank()) return false
        val intent = Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .setPackage(appId)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }
}
