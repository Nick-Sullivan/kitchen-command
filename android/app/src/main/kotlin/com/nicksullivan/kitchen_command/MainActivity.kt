package com.nicksullivan.kitchen_command

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.AlarmClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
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
