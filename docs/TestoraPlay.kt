package com.example.game // TODO: your game's package

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Tells Testora Pro how far a player is. Copy this file into the game; it needs
 * no libraries, only the INTERNET permission. See game-integration.md.
 *
 * Nothing is sent for players who didn't open the game from Testora Pro.
 */
object TestoraPlay {
    private const val SERVER = "https://testora-mu.vercel.app/api/play"

    /** The ID of the "Play for 5 minutes" goal, or null if there is none. */
    var playTimeGoal: String? = null

    private val main = Handler(Looper.getMainLooper())
    private val network = Executors.newSingleThreadExecutor()
    private var playingSince = 0L
    private lateinit var app: Context

    private val saved get() = app.getSharedPreferences("testora", Context.MODE_PRIVATE)
    private val code get() = saved.getString("code", null)

    /** Call in onCreate and onNewIntent: picks up the code Testora Pro sent. */
    fun opened(activity: Activity, intent: Intent?) {
        app = activity.applicationContext
        if (intent == null) return
        activity.intent = intent
        // Reopened from the recent apps: the link is an old one.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val link = intent.data ?: return
        if (link.scheme != "testoraplay") return
        val sent = link.getQueryParameter("code") ?: return
        // A new day, or a new player: everything is counted from zero.
        if (sent != code) saved.edit().clear().putString("code", sent).apply()
        send()
    }

    /** Call in onResume. */
    fun resumed() {
        playingSince = SystemClock.elapsedRealtime()
        main.postDelayed(everyMinute, 60_000)
    }

    /** Call in onPause. */
    fun paused() {
        main.removeCallbacks(everyMinute)
        countTime()
        send()
    }

    /** The player did [amount] more of a goal, such as 1 level or 20 coins. */
    fun add(goalId: String, amount: Int = 1) {
        if (code == null) return
        saved.edit().putInt("goal.$goalId", saved.getInt("goal.$goalId", 0) + amount).apply()
        send()
    }

    private val everyMinute = object : Runnable {
        override fun run() {
            countTime()
            send()
            main.postDelayed(this, 60_000)
        }
    }

    private fun countTime() {
        val now = SystemClock.elapsedRealtime()
        val played = now - playingSince
        playingSince = now
        if (code != null) saved.edit().putLong("ms", saved.getLong("ms", 0) + played).apply()
    }

    private fun send() {
        val code = code ?: return
        val goals = JSONObject()
        for ((key, value) in saved.all) {
            if (key.startsWith("goal.")) goals.put(key.removePrefix("goal."), value)
        }
        playTimeGoal?.let { goals.put(it, saved.getLong("ms", 0) / 60_000) }
        val installedAt = app.packageManager.getPackageInfo(app.packageName, 0).firstInstallTime
        val body = JSONObject().put("code", code).put("installedAt", installedAt).put("goals", goals)
        network.execute {
            try {
                val connection = URL(SERVER).openConnection() as HttpURLConnection
                connection.connectTimeout = 15_000
                connection.readTimeout = 15_000
                connection.requestMethod = "POST"
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(body.toString().toByteArray()) }
                // 410: the code was for another day. Stop until there is a new one.
                if (connection.responseCode == 410) {
                    main.post { if (this.code == code) saved.edit().clear().apply() }
                }
                connection.disconnect()
            } catch (e: Exception) {
                // Offline: the totals are kept and sent the next time.
            }
        }
    }
}
