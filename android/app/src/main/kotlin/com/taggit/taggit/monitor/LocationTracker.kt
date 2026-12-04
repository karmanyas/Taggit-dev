package com.taggit.taggit.monitor

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.util.Log
import androidx.core.content.ContextCompat

/**
 * Keeps a recent phone location while the service may use location, so each
 * sighting is stored with where the phone was. Asks the fused or network
 * provider for at most one fix a minute, and only after the phone has moved
 * 25 m, plus free passive updates from other apps' requests.
 */
class LocationTracker(context: Context) {
    private val appContext = context.applicationContext
    private val manager: LocationManager? = appContext.getSystemService(LocationManager::class.java)
    private val listeners = mutableListOf<LocationListener>()

    var latest: Location? = null
        private set

    val isRunning: Boolean get() = listeners.isNotEmpty()

    @SuppressLint("MissingPermission")
    fun start() {
        val manager = manager ?: return
        if (isRunning || !hasLocationPermission(appContext)) return
        latest = recentLastKnown(manager)
        val requests = listOfNotNull(
            activeProvider(manager)?.let { Request(it, ACTIVE_INTERVAL_MS, ACTIVE_DISTANCE_M) },
            Request(LocationManager.PASSIVE_PROVIDER, PASSIVE_INTERVAL_MS, 0f),
        )
        for (request in requests) {
            val listener = Listener()
            try {
                manager.requestLocationUpdates(
                    request.provider,
                    request.intervalMs,
                    request.distanceM,
                    listener,
                    Looper.getMainLooper(),
                )
                listeners += listener
            } catch (e: RuntimeException) {
                Log.w(TAG, "No location updates from ${request.provider}", e)
            }
        }
    }

    fun stop() {
        listeners.forEach { listener -> runCatching { manager?.removeUpdates(listener) } }
        listeners.clear()
    }

    private fun activeProvider(manager: LocationManager): String? {
        val candidates = buildList {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) add(LocationManager.FUSED_PROVIDER)
            add(LocationManager.NETWORK_PROVIDER)
            add(LocationManager.GPS_PROVIDER)
        }
        return candidates.firstOrNull { provider ->
            runCatching { manager.isProviderEnabled(provider) }.getOrDefault(false)
        }
    }

    @SuppressLint("MissingPermission")
    private fun recentLastKnown(manager: LocationManager): Location? {
        val now = System.currentTimeMillis()
        return manager.getProviders(true)
            .mapNotNull { runCatching { manager.getLastKnownLocation(it) }.getOrNull() }
            .filter { now - it.time < LAST_KNOWN_MAX_AGE_MS }
            .maxByOrNull { it.time }
    }

    private fun accept(location: Location) {
        val current = latest
        if (current == null || location.time >= current.time) latest = location
    }

    private data class Request(val provider: String, val intervalMs: Long, val distanceM: Float)

    private inner class Listener : LocationListener {
        override fun onLocationChanged(location: Location) = accept(location)

        // These three are abstract before API 30: without them older Android
        // versions crash when they call them.
        @Deprecated("Deprecated in Java")
        override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit

        override fun onProviderEnabled(provider: String) = Unit

        override fun onProviderDisabled(provider: String) = Unit
    }

    companion object {
        private const val TAG = "TaggitMonitor"
        private const val ACTIVE_INTERVAL_MS = 60_000L
        private const val ACTIVE_DISTANCE_M = 25f
        private const val PASSIVE_INTERVAL_MS = 30_000L
        private const val LAST_KNOWN_MAX_AGE_MS = 10 * 60_000L

        fun hasLocationPermission(context: Context): Boolean =
            listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
                .any {
                    ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED
                }
    }
}
