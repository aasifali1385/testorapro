package com.testorapro.app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Opens a game with the player's code (see
        // lib/app/data/services/game_launcher.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "testora/games")
            .setMethodCallHandler { call, result ->
                if (call.method == "open") {
                    result.success(openGame(call.argument<String>("appId"), call.argument<String>("link")))
                } else {
                    result.notImplemented()
                }
            }
    }

    /// Opens [link] in the app with this ID. False when it isn't installed or
    /// doesn't know the link. Works without listing the app under <queries>.
    private fun openGame(appId: String?, link: String?): Boolean {
        if (appId.isNullOrBlank() || link.isNullOrBlank()) return false
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(link))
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
