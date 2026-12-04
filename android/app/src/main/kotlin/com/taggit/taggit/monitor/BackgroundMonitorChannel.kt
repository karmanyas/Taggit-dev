package com.taggit.taggit.monitor

import android.content.Context
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONException

/**
 * The Flutter side of the background monitor. Its Dart counterpart is
 * lib/features/alerts/data/platform_background_monitor.dart.
 *
 * - `start(json)`: stores the config and starts (or updates) the service.
 *   Errors: `missing_permission`, `invalid_config`, `start_failed`.
 * - `stop()`: stops the service and forgets the config and pending sightings.
 * - `takeSightings()`: returns and forgets the sightings recorded in the background.
 */
class BackgroundMonitorChannel(context: Context) : MethodChannel.MethodCallHandler {
    private val appContext = context.applicationContext
    private val store = MonitorStore(appContext)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> start(call.arguments as? String, result)
            "stop" -> {
                store.clear()
                TagMonitorService.stop(appContext)
                MonitorNotifications.cancelPaused(appContext)
                result.success(null)
            }
            "takeSightings" -> result.success(store.takeSightings())
            "suspendTag" -> {
                val id = call.argument<String>("id")?.uppercase()
                val seconds = call.argument<Number>("seconds")?.toLong() ?: 0L
                if (id != null && seconds > 0) {
                    TagMonitorService.running?.suspendTag(id, seconds.coerceAtMost(600) * 1000)
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun start(json: String?, result: MethodChannel.Result) {
        val config = try {
            MonitorConfig.parse(json.orEmpty())
        } catch (e: JSONException) {
            result.error("invalid_config", e.message, null)
            return
        }
        if (config.tags.isEmpty()) {
            result.error("invalid_config", "No TAGGITs to watch", null)
            return
        }
        if (!TagMonitorService.hasScanPermissions(appContext)) {
            result.error("missing_permission", "Nearby devices or precise location not granted", null)
            return
        }
        store.saveConfig(json.orEmpty())
        try {
            TagMonitorService.start(appContext)
            result.success(null)
        } catch (e: RuntimeException) {
            // e.g. ForegroundServiceStartNotAllowedException when the app isn't on screen.
            Log.w("TaggitMonitor", "Couldn't start the monitor", e)
            result.error("start_failed", e.message, null)
        }
    }

    companion object {
        const val NAME = "com.taggit.taggit/background_monitor"
    }
}
