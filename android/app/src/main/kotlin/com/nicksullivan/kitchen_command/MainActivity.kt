package com.nicksullivan.kitchen_command

import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.AlarmClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Android 12 and later fade the launch screen out, which flickers over
        // the same picture in the app's first frame (lib/loading_cover.dart).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { it.remove() }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Called from lib/cooking_timer.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kitchen_command/timer")
            .setMethodCallHandler { call, result ->
                if (call.method == "start") {
                    result.success(
                        startTimer(call.argument<Int>("seconds")!!, call.argument<String>("label")!!),
                    )
                } else {
                    result.notImplemented()
                }
            }
    }

    /** Starts a timer in the clock app; false if there isn't one. */
    private fun startTimer(seconds: Int, label: String): Boolean =
        try {
            startActivity(
                Intent(AlarmClock.ACTION_SET_TIMER)
                    .putExtra(AlarmClock.EXTRA_LENGTH, seconds)
                    .putExtra(AlarmClock.EXTRA_MESSAGE, label)
                    .putExtra(AlarmClock.EXTRA_SKIP_UI, true),
            )
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
}
