package com.taggit.taggit

import android.view.WindowManager
import com.taggit.taggit.monitor.BackgroundMonitorChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, BackgroundMonitorChannel.NAME)
            .setMethodCallHandler(BackgroundMonitorChannel(applicationContext))
        // Keeps the screen on while calibrating distance: Android pauses the
        // app's (unfiltered) Bluetooth scan when the screen turns off.
        MethodChannel(messenger, SCREEN_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "keepOn") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val on = call.arguments as? Boolean ?: false
            runOnUiThread {
                if (on) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
            }
            result.success(null)
        }
    }

    private companion object {
        const val SCREEN_CHANNEL = "com.taggit.taggit/screen"
    }
}
