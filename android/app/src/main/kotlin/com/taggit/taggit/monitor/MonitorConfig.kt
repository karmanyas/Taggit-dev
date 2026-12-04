package com.taggit.taggit.monitor

import org.json.JSONObject

/**
 * One TAGGIT to watch. [alertTitle] ("Keys is out of range") and [distanceTitle]
 * ("Keys is more than 5 m away") come localised from Flutter.
 */
data class MonitoredTag(
    val id: String,
    val name: String,
    val alertTitle: String,
    val distanceTitle: String = alertTitle,
)

/**
 * User-facing text, localised by the Flutter side and stored with the config so the
 * service can run, and restart after a reboot, without Flutter.
 */
data class MonitorText(
    val monitorChannel: String,
    val alertsChannel: String,
    val watchingTitle: String,
    val watchingBody: String,
    val bluetoothOff: String,
    val alertBody: String,
    val showLocation: String,
    val pausedTitle: String,
    val pausedBody: String,
    val locationOff: String = bluetoothOff,
    val distanceChannel: String = alertsChannel,
    val distanceBody: String = alertBody,
    val pauseHour: String = "Pause 1 hour",
)

/**
 * What the background monitor watches. Flutter sends it as JSON; the format is
 * `MonitorSetup.toJson()` in lib/features/alerts/domain/background_monitor.dart.
 */
data class MonitorConfig(
    val tags: List<MonitoredTag>,
    val alertAfterMs: Long,
    val simulate: Boolean,
    val text: MonitorText,
) {
    val tagIds: Set<String> get() = tags.mapTo(LinkedHashSet()) { it.id }

    fun tag(id: String): MonitoredTag? = tags.firstOrNull { it.id == id }

    companion object {
        /** Throws [org.json.JSONException] on malformed input. */
        fun parse(json: String): MonitorConfig {
            val root = JSONObject(json)
            val tags = root.getJSONArray("tags")
            val text = root.getJSONObject("text")
            return MonitorConfig(
                tags = List(tags.length()) { i ->
                    val tag = tags.getJSONObject(i)
                    val alertTitle = tag.getString("alertTitle")
                    MonitoredTag(
                        id = tag.getString("id").uppercase(),
                        name = tag.getString("name"),
                        alertTitle = alertTitle,
                        distanceTitle = tag.optString("distanceTitle", alertTitle),
                    )
                },
                alertAfterMs = root.getLong("alertAfterSeconds") * 1000,
                simulate = root.optBoolean("simulate", false),
                text = MonitorText(
                    monitorChannel = text.getString("monitorChannel"),
                    alertsChannel = text.getString("alertsChannel"),
                    watchingTitle = text.getString("watchingTitle"),
                    watchingBody = text.getString("watchingBody"),
                    bluetoothOff = text.getString("bluetoothOff"),
                    alertBody = text.getString("alertBody"),
                    showLocation = text.getString("showLocation"),
                    pausedTitle = text.getString("pausedTitle"),
                    pausedBody = text.getString("pausedBody"),
                    locationOff = text.optString("locationOff", text.getString("bluetoothOff")),
                    distanceChannel = text.optString("distanceChannel", text.getString("alertsChannel")),
                    distanceBody = text.optString("distanceBody", text.getString("alertBody")),
                    pauseHour = text.optString("pauseHour", "Pause 1 hour"),
                ),
            )
        }
    }
}
