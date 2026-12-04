package com.taggit.taggit.monitor

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Fires at the monitor's next deadline (see TagMonitorService.scheduleCheck).
 * Inexact, but allowed to wake the phone, including in battery-saving idle.
 */
class MonitorAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        TagMonitorService.running?.onAlarm()
    }

    companion object {
        fun schedule(context: Context, atMs: Long) {
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, pendingIntent(context))
        }

        fun cancel(context: Context) {
            context.getSystemService(AlarmManager::class.java)?.cancel(pendingIntent(context))
        }

        private fun pendingIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, MonitorAlarmReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}

/**
 * After a reboot or an app update the monitor isn't running, and can't restart
 * with location access on its own. If alerts were on, say so: tapping opens
 * TAGGIT, which starts it again.
 */
class MonitorRestartReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED &&
            intent.action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            return
        }
        if (TagMonitorService.running != null) return
        val config = MonitorStore(context).loadConfig() ?: return
        if (config.tags.isEmpty()) return
        MonitorNotifications.ensureChannels(context, config.text)
        MonitorNotifications.showPaused(context, config.text)
    }
}

/** Buttons on the monitor's notifications. */
class MonitorActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_PAUSE) return
        val tagId = intent.getStringExtra(EXTRA_TAG_ID) ?: return
        val forMs = intent.getLongExtra(EXTRA_FOR_MS, 0L).coerceIn(0L, 24 * 60 * 60_000L)
        MonitorStore(context).pause(tagId, System.currentTimeMillis() + forMs)
        MonitorNotifications.cancelAlert(context, tagId)
        TagMonitorService.running?.onPaused(tagId)
    }

    companion object {
        const val ACTION_PAUSE = "com.taggit.taggit.monitor.PAUSE_DISTANCE_ALERT"
        const val EXTRA_TAG_ID = "tagId"
        const val EXTRA_FOR_MS = "forMs"
    }
}
