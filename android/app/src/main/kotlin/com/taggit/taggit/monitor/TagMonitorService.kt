package com.taggit.taggit.monitor

import android.Manifest
import android.annotation.SuppressLint
import android.app.Service
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import kotlin.math.abs

/**
 * Watches the user's TAGGITs while the app is in the background or closed, and
 * posts an out-of-range alert when one goes unheard for [MonitorConfig.alertAfterMs].
 *
 * It's a foreground service ("Watching 2 TAGGITs" stays in the notification shade)
 * because that is the only way Android lets an app keep scanning for Bluetooth in
 * the background. It also runs with location access: the app's scan permission
 * doesn't disclaim location, so Android only delivers background scan results to
 * an app that may use location, and each sighting is stored with where the phone
 * was. That access is only granted to a service started while the app is on
 * screen, so after a reboot, an update or Android stopping it, the service doesn't
 * run on half-power: it posts "Open TAGGIT to turn them back on" instead.
 *
 * The config comes from Flutter through [BackgroundMonitorChannel] and is kept in
 * [MonitorStore]. Sightings are kept there too until the app takes them.
 */
class TagMonitorService : Service() {
    private data class Heard(val atMs: Long, val location: Location?)

    private val handler = Handler(Looper.getMainLooper())
    private val rescan = Runnable { restartScan() }
    private lateinit var store: MonitorStore
    private lateinit var location: LocationTracker
    private var config: MonitorConfig? = null
    private var tracker: RangeTracker? = null
    private var scanner: TagScanner? = null
    private var scanningIds: Set<String> = emptySet()
    private var scanningPower = ScanPower.BALANCED
    private val startQuota = StartQuota(maxStarts = 3, windowMs = 30_000)
    private var bluetoothOn = false

    /**
     * Android withholds scan results from this app while location is off (its
     * scan permission doesn't disclaim location), so silence means nothing then.
     */
    private var locationOn = true
    private var usesLocation = false
    private var alarmAtMs: Long? = null
    private val lastHeard = HashMap<String, Heard>()
    private val lastStoredMs = HashMap<String, Long>()

    private val bluetoothReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, BluetoothAdapter.ERROR)) {
                BluetoothAdapter.STATE_ON -> onRadiosChanged(bluetooth = true)
                BluetoothAdapter.STATE_TURNING_OFF, BluetoothAdapter.STATE_OFF ->
                    onRadiosChanged(bluetooth = false)
            }
        }
    }

    private val locationReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            onRadiosChanged(location = isLocationOn(context))
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        store = MonitorStore(this)
        location = LocationTracker(this)
        bluetoothOn = isBluetoothOn(this)
        locationOn = isLocationOn(this)
        ContextCompat.registerReceiver(
            this,
            bluetoothReceiver,
            IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
        ContextCompat.registerReceiver(
            this,
            locationReceiver,
            IntentFilter(LocationManager.MODE_CHANGED_ACTION),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
        running = this
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // A null intent is Android restarting the service after stopping the app.
        val fromApp = intent?.getBooleanExtra(EXTRA_FROM_APP, false) == true
        return if (reload(fromApp)) START_STICKY else START_NOT_STICKY
    }

    /** Applies the stored config. Returns false, and stops, when it can't watch. */
    fun reload(fromApp: Boolean): Boolean {
        val config = store.loadConfig()
        // startForeground first, whatever happens next: after startForegroundService,
        // stopping without it crashes the app.
        val canWatch = goForeground(config, fromApp)
        if (config == null || config.tags.isEmpty()) {
            stopSelf()
            return false
        }
        if (!canWatch) {
            MonitorNotifications.showPaused(this, config.text)
            stopSelf()
            return false
        }
        MonitorNotifications.cancelPaused(this)
        apply(config)
        return true
    }

    /** Called by [MonitorAlarmReceiver]: the next deadline has passed. */
    fun onAlarm() {
        alarmAtMs = null
        checkSilence()
    }

    /** True when running in the foreground with location access. */
    private fun goForeground(config: MonitorConfig?, fromApp: Boolean): Boolean {
        MonitorNotifications.ensureChannels(this, config?.text)
        val notification = MonitorNotifications.ongoing(this, config, problemText(config))
        val base = ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
        val withLocation = base or ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
        val locationAllowed = (fromApp || usesLocation) && hasFineLocation(this)
        val attempts = if (locationAllowed) listOf(withLocation, base) else listOf(base)
        for (type in attempts) {
            try {
                ServiceCompat.startForeground(this, MonitorNotifications.ONGOING_ID, notification, type)
                usesLocation = type == withLocation
                return usesLocation
            } catch (e: RuntimeException) {
                Log.w(TAG, "startForeground(type=$type) refused", e)
            }
        }
        usesLocation = false
        return false
    }

    private fun apply(config: MonitorConfig) {
        val previous = this.config
        this.config = config
        if (tracker == null || previous?.alertAfterMs != config.alertAfterMs) {
            tracker = RangeTracker(config.alertAfterMs)
        }
        val ids = config.tagIds
        previous?.tagIds?.minus(ids)?.forEach { id ->
            MonitorNotifications.cancelAlert(this, id)
            lastHeard.remove(id)
            lastStoredMs.remove(id)
        }
        tracker?.retainOnly(ids)
        if (scanner == null || previous?.simulate != config.simulate) {
            scanner?.stop()
            scanner = if (config.simulate) SimulatedTagScanner() else BluetoothTagScanner(this)
            scanningIds = emptySet()
        }
        if (ids != scanningIds) restartScan()
        location.start()
        scheduleCheck()
    }

    private fun restartScan() {
        handler.removeCallbacks(rescan)
        val config = config ?: return
        val scanner = scanner ?: return
        scanner.stop()
        scanningIds = emptySet()
        if (!canHear(config)) return
        // Android refuses, silently, a 6th scan start within 30 s.
        val wait = startQuota.waitMs(SystemClock.elapsedRealtime())
        if (wait > 0) {
            handler.postDelayed(rescan, wait)
            return
        }
        startQuota.started(SystemClock.elapsedRealtime())
        val power = scanPower()
        if (scanner.start(config.tagIds, power, ::onSighting)) {
            scanningIds = config.tagIds
            scanningPower = power
            // Android 14+ downgrades a scan that has run for 10 minutes.
            handler.postDelayed(rescan, RESCAN_EVERY_MS)
        } else {
            handler.postDelayed(rescan, RETRY_SCAN_MS)
        }
    }

    /** BALANCED for presence; live distance needs every broadcast. */
    private fun scanPower(): ScanPower = ScanPower.BALANCED

    private fun onSighting(sighting: TagSighting) {
        val config = config ?: return
        val id = sighting.id
        if (config.tag(id) == null) return
        val now = sighting.atMs
        val heard = Heard(now, location.latest)
        lastHeard[id] = heard
        if (tracker?.heard(id, now) == true) MonitorNotifications.cancelAlert(this, id)
        if (now - (lastStoredMs[id] ?: 0L) >= STORE_EVERY_MS) remember(id, heard)
        checkSilence(now)
    }

    private fun checkSilence(now: Long = System.currentTimeMillis()) {
        val config = config ?: return
        val tracker = tracker ?: return
        for (id in tracker.newlySilent(now)) {
            val tag = config.tag(id) ?: continue
            val heard = lastHeard[id] ?: continue
            remember(id, heard) // the last moment it was heard, and where the phone was
            MonitorNotifications.showAlert(this, tag, config.text, heard.atMs, heard.location)
        }
        scheduleCheck()
    }

    /**
     * Wakes the phone at the next deadline, so a tag going quiet is noticed even
     * when nothing else wakes the phone. Every sighting pushes the deadline back,
     * so the alarm only fires once a tag has actually gone quiet. It's moved only
     * when it's more than [ALARM_SLACK_MS] off, to keep AlarmManager calls rare.
     */
    private fun scheduleCheck() {
        val deadline = tracker?.nextDeadline()
        val scheduled = alarmAtMs
        if (deadline == null) {
            if (scheduled != null) {
                MonitorAlarmReceiver.cancel(this)
                alarmAtMs = null
            }
            return
        }
        if (scheduled != null && abs(scheduled - deadline) <= ALARM_SLACK_MS) return
        MonitorAlarmReceiver.schedule(this, deadline)
        alarmAtMs = deadline
    }

    private fun remember(id: String, heard: Heard) {
        lastStoredMs[id] = heard.atMs
        store.recordSighting(
            StoredSighting(id, heard.atMs, heard.location?.latitude, heard.location?.longitude),
        )
    }

    /** Bluetooth or location switched on or off. */
    private fun onRadiosChanged(bluetooth: Boolean = bluetoothOn, location: Boolean = locationOn) {
        val config = config
        val before = config != null && canHear(config)
        bluetoothOn = bluetooth
        locationOn = location
        if (config == null || config.simulate) return
        val now = canHear(config)
        if (now != before) {
            if (now) {
                tracker?.resume(System.currentTimeMillis())
                onListeningResumed()
                restartScan()
            } else {
                tracker?.pause()
                onListeningPaused()
                handler.removeCallbacks(rescan)
                scanner?.stop()
                scanningIds = emptySet()
            }
            scheduleCheck()
        }
        MonitorNotifications.updateOngoing(this, config, problemText(config))
    }

    /** Whether anything can be heard at all. */
    private fun canHear(config: MonitorConfig) = config.simulate || (bluetoothOn && locationOn)

    private fun problemText(config: MonitorConfig?): String? = when {
        config == null || config.simulate -> null
        !bluetoothOn -> config.text.bluetoothOff
        !locationOn -> config.text.locationOff
        else -> null
    }

    /** Silence stops meaning anything (Bluetooth or location off). */
    private fun onListeningPaused() {}

    /** Listening again: every tag must be seen near again before a distance alert. */
    private fun onListeningResumed() {}

    /** "Pause 1 hour" on [tagId]'s distance alert (already stored and cancelled). */
    fun onPaused(tagId: String) {}

    /**
     * The app is about to connect to [tagId], or calibrate it: a connected beacon
     * stops advertising, so ignore its silence for [forMs].
     */
    fun suspendTag(tagId: String, forMs: Long) {
        tracker?.suspend(tagId, System.currentTimeMillis() + forMs)
        scheduleCheck()
    }

    override fun onDestroy() {
        if (running === this) running = null
        handler.removeCallbacksAndMessages(null)
        scanner?.stop()
        location.stop()
        MonitorAlarmReceiver.cancel(this)
        unregisterReceiver(bluetoothReceiver)
        unregisterReceiver(locationReceiver)
        // Keep the newest sightings for the app, unless monitoring was switched off
        // (the channel clears the store before stopping the service).
        if (store.hasConfig()) {
            lastHeard.forEach { (id, heard) ->
                if ((lastStoredMs[id] ?: 0L) < heard.atMs) remember(id, heard)
            }
        }
        super.onDestroy()
    }

    companion object {
        private const val TAG = "TaggitMonitor"
        private const val EXTRA_FROM_APP = "fromApp"

        /** How often a sighting is stored per tag, like DeviceMonitor.persistEvery. */
        private const val STORE_EVERY_MS = 30_000L
        private const val RESCAN_EVERY_MS = 9 * 60_000L
        private const val RETRY_SCAN_MS = 30_000L
        private const val ALARM_SLACK_MS = 10_000L

        /** The running instance. The service and everything calling it share the main thread. */
        @SuppressLint("StaticFieldLeak") // cleared in onDestroy
        var running: TagMonitorService? = null
            private set

        /** Starts the service, or has the running one reload its config. Call from the app. */
        fun start(context: Context) {
            val service = running
            if (service != null) {
                service.reload(fromApp = true)
                return
            }
            val intent = Intent(context, TagMonitorService::class.java)
                .putExtra(EXTRA_FROM_APP, true)
            ContextCompat.startForegroundService(context, intent)
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, TagMonitorService::class.java))
        }

        /**
         * Everything background scanning needs: "Nearby devices" on Android 12+, and
         * precise location, without which Android withholds the results.
         */
        fun hasScanPermissions(context: Context): Boolean {
            val nearby = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                ContextCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_SCAN) ==
                PackageManager.PERMISSION_GRANTED
            return nearby && hasFineLocation(context)
        }

        private fun hasFineLocation(context: Context): Boolean =
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED

        private fun isLocationOn(context: Context): Boolean {
            val manager = context.getSystemService(LocationManager::class.java) ?: return true
            return LocationManagerCompat.isLocationEnabled(manager)
        }

        private fun isBluetoothOn(context: Context): Boolean =
            context.getSystemService(BluetoothManager::class.java)?.adapter?.isEnabled == true
    }
}
