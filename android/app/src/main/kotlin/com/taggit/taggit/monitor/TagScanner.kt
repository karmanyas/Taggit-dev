package com.taggit.taggit.monitor

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import kotlin.math.log10
import kotlin.math.roundToInt

/** How hard to listen. */
enum class ScanPower {
    /** About 25% of the time (Android 13+: 183 ms every 730 ms): presence only. */
    BALANCED,

    /** Continuously: about one reading per broadcast, needed for live distance. */
    LOW_LATENCY,
}

/** Reports when a watched tag is heard. Callbacks arrive on the main thread. */
interface TagScanner {
    /**
     * Starts reporting sightings of [ids] (canonical MAC addresses) at [power].
     * False if it can't scan now.
     */
    fun start(ids: Set<String>, power: ScanPower, onSighting: (TagSighting) -> Unit): Boolean

    fun stop()
}

/**
 * Real Bluetooth LE. Filtering by address is what lets Android keep delivering
 * results with the screen off. Legacy advertising on the 1M PHY only (TAGGITs
 * use nothing else), so Android 15+ doesn't spend half the listening time on
 * the Coded PHY. Sighting times are the packets' receive times.
 */
class BluetoothTagScanner(context: Context) : TagScanner {
    private val adapter: BluetoothAdapter? =
        context.getSystemService(BluetoothManager::class.java)?.adapter
    private var callback: ScanCallback? = null

    // TagMonitorService only runs once the scan permission is granted.
    @SuppressLint("MissingPermission")
    override fun start(ids: Set<String>, power: ScanPower, onSighting: (TagSighting) -> Unit): Boolean {
        stop()
        val scanner = adapter?.takeIf { it.isEnabled }?.bluetoothLeScanner ?: return false
        val filters = ids.filter(BluetoothAdapter::checkBluetoothAddress)
            .map { ScanFilter.Builder().setDeviceAddress(it).build() }
        if (filters.isEmpty()) return false
        val settings = ScanSettings.Builder()
            .setScanMode(
                when (power) {
                    ScanPower.BALANCED -> ScanSettings.SCAN_MODE_BALANCED
                    ScanPower.LOW_LATENCY -> ScanSettings.SCAN_MODE_LOW_LATENCY
                },
            )
            .setCallbackType(ScanSettings.CALLBACK_TYPE_ALL_MATCHES)
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    setLegacy(true)
                    setPhy(BluetoothDevice.PHY_LE_1M)
                }
            }
            .build()
        val scanCallback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, result: ScanResult) {
                onSighting(sightingOf(result))
            }

            override fun onBatchScanResults(results: MutableList<ScanResult>) {
                results.forEach { onSighting(sightingOf(it)) }
            }

            override fun onScanFailed(errorCode: Int) {
                Log.w(TAG, "Background scan failed: $errorCode")
            }
        }
        return try {
            scanner.startScan(filters, settings, scanCallback)
            callback = scanCallback
            true
        } catch (e: RuntimeException) {
            Log.w(TAG, "Background scan refused", e)
            false
        }
    }

    @SuppressLint("MissingPermission")
    override fun stop() {
        val scanCallback = callback ?: return
        callback = null
        try {
            adapter?.takeIf { it.isEnabled }?.bluetoothLeScanner?.stopScan(scanCallback)
        } catch (e: RuntimeException) {
            Log.w(TAG, "Stopping the background scan failed", e)
        }
    }

    private fun sightingOf(result: ScanResult): TagSighting {
        val record = result.scanRecord
        val serviceData = record?.serviceData.orEmpty()
            .mapKeys { (uuid, _) -> uuid.toString().lowercase() }
        val manufacturer = record?.manufacturerSpecificData
        val manufacturerData = if (manufacturer == null) {
            emptyList()
        } else {
            List(manufacturer.size()) { manufacturer.valueAt(it) }.filterNotNull()
        }
        // Packet receive time, from the radio's timestamp.
        val ageMs = (SystemClock.elapsedRealtimeNanos() - result.timestampNanos) / 1_000_000
        return TagSighting(
            id = result.device.address.uppercase(),
            rssi = result.rssi,
            atMs = System.currentTimeMillis() - ageMs.coerceIn(0, 60_000),
            announcedRssiAt1m = TagBroadcast.rssiAt1m(serviceData, manufacturerData),
        )
    }

    private companion object {
        const val TAG = "TaggitMonitor"
    }
}

/**
 * For emulators (no Bluetooth radio) and demos, like the app's SimulatedBleScanner.
 * Every third tag stays silent; the others sit 2 m away. The first tag acts out a
 * walk, every 3 minutes: 20 s at 1 m, walks to 8 m over 15 s (crossing 5 m), stays
 * 25 s, then goes silent for 2 minutes. So the distance alert, the out-of-range
 * alert, and both clearing, can all be seen. Signal: -65 dBm at 1 m, exponent 3,
 * with +/-3 dB of deterministic noise, one reading per second.
 */
class SimulatedTagScanner : TagScanner {
    private val handler = Handler(Looper.getMainLooper())
    private var tick: Runnable? = null

    override fun start(ids: Set<String>, power: ScanPower, onSighting: (TagSighting) -> Unit): Boolean {
        stop()
        val ordered = ids.toList()
        val startedAt = SystemClock.elapsedRealtime()
        var step = 0
        val runnable = object : Runnable {
            override fun run() {
                val elapsed = SystemClock.elapsedRealtime() - startedAt
                ordered.forEachIndexed { i, id ->
                    if (i % 3 == 1) return@forEachIndexed
                    val distance = if (i == 0) walk(elapsed % CYCLE_MS) else 2.0
                    if (distance != null) {
                        val noise = NOISE[(step + i * 3) % NOISE.size]
                        val rssi = (RSSI_AT_1M - 30 * log10(distance)).roundToInt() + noise
                        onSighting(TagSighting(id, rssi, System.currentTimeMillis(), RSSI_AT_1M))
                    }
                }
                step++
                handler.postDelayed(this, EVERY_MS)
            }
        }
        tick = runnable
        handler.post(runnable)
        return true
    }

    override fun stop() {
        tick?.let(handler::removeCallbacks)
        tick = null
    }

    /** Metres from the phone at [t] ms into the cycle, or null while silent. */
    private fun walk(t: Long): Double? = when {
        t < 20_000 -> 1.0
        t < 35_000 -> 1.0 + 7.0 * (t - 20_000) / 15_000.0
        t < 60_000 -> 8.0
        else -> null
    }

    private companion object {
        const val EVERY_MS = 1_000L
        const val CYCLE_MS = 180_000L
        const val RSSI_AT_1M = -65
        val NOISE = intArrayOf(0, 2, -1, 3, -2, 1, -3, 0, 2, -1, 1, -2)
    }
}
