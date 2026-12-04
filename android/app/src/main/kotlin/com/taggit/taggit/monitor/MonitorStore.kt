package com.taggit.taggit.monitor

import android.content.Context
import android.util.Log
import org.json.JSONException
import org.json.JSONObject

/** A sighting recorded in the background, waiting for the app to pick it up. */
data class StoredSighting(
    val id: String,
    val seenAtMs: Long,
    val latitude: Double?,
    val longitude: Double?,
)

/**
 * The monitor's own preferences file, separate from Flutter's: the config the
 * service runs with, and the newest sighting per tag until the app takes them.
 */
class MonitorStore(context: Context) {
    private val prefs =
        context.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    fun loadConfig(): MonitorConfig? {
        val json = prefs.getString(KEY_CONFIG, null) ?: return null
        return try {
            MonitorConfig.parse(json)
        } catch (e: JSONException) {
            Log.w(TAG, "Ignoring unreadable monitor config", e)
            null
        }
    }

    fun hasConfig(): Boolean = prefs.contains(KEY_CONFIG)

    fun saveConfig(json: String) {
        prefs.edit().putString(KEY_CONFIG, json).apply()
    }

    /** Until when (wall clock, ms) the user paused [tagId]'s distance alert, if they did. */
    @Synchronized
    fun pausedUntil(tagId: String): Long? =
        readPauses().optLong(tagId, 0L).takeIf { it > System.currentTimeMillis() }

    /** "Pause 1 hour" on a distance alert. */
    @Synchronized
    fun pause(tagId: String, untilMs: Long) {
        val pauses = readPauses()
        pauses.put(tagId, untilMs)
        val now = System.currentTimeMillis()
        pauses.keys().asSequence().toList()
            .filter { pauses.optLong(it) <= now }
            .forEach { pauses.remove(it) }
        prefs.edit().putString(KEY_PAUSES, pauses.toString()).apply()
    }

    private fun readPauses(): JSONObject {
        val json = prefs.getString(KEY_PAUSES, null) ?: return JSONObject()
        return try {
            JSONObject(json)
        } catch (e: JSONException) {
            JSONObject()
        }
    }

    /** Forgets the config and every pending sighting (sign-out, alerts switched off). */
    @Synchronized
    fun clear() {
        prefs.edit().clear().apply()
    }

    /** Keeps the newest sighting per tag. */
    @Synchronized
    fun recordSighting(sighting: StoredSighting) {
        val all = readSightings()
        val previous = all.optJSONObject(sighting.id)
        if (previous != null && previous.optLong("seenAt") >= sighting.seenAtMs) return
        all.put(
            sighting.id,
            JSONObject().apply {
                put("seenAt", sighting.seenAtMs)
                if (sighting.latitude != null && sighting.longitude != null) {
                    put("latitude", sighting.latitude)
                    put("longitude", sighting.longitude)
                }
            },
        )
        prefs.edit().putString(KEY_SIGHTINGS, all.toString()).apply()
    }

    /** Returns and forgets the pending sightings, shaped for the method channel. */
    @Synchronized
    fun takeSightings(): List<Map<String, Any>> {
        val all = readSightings()
        prefs.edit().remove(KEY_SIGHTINGS).apply()
        return all.keys().asSequence().map { id ->
            val sighting = all.getJSONObject(id)
            buildMap {
                put("id", id)
                put("seenAt", sighting.getLong("seenAt"))
                if (sighting.has("latitude") && sighting.has("longitude")) {
                    put("latitude", sighting.getDouble("latitude"))
                    put("longitude", sighting.getDouble("longitude"))
                }
            }
        }.toList()
    }

    private fun readSightings(): JSONObject {
        val json = prefs.getString(KEY_SIGHTINGS, null) ?: return JSONObject()
        return try {
            JSONObject(json)
        } catch (e: JSONException) {
            JSONObject()
        }
    }

    private companion object {
        const val TAG = "TaggitMonitor"
        const val FILE = "taggit_background_monitor"
        const val KEY_CONFIG = "config"
        const val KEY_SIGHTINGS = "sightings"
        const val KEY_PAUSES = "pauses"
    }
}
