package com.taggit.taggit.monitor

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationChannelCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.taggit.taggit.R

/** The monitor's two notification channels: a quiet ongoing one, and loud alerts. */
object MonitorNotifications {
    const val ONGOING_ID = 1001
    private const val ALERT_ID = 2001
    private const val PAUSED_ID = 3001
    private const val MONITOR_CHANNEL = "taggit_monitor"
    private const val ALERTS_CHANNEL = "taggit_out_of_range"
    private const val DISTANCE_CHANNEL = "taggit_distance"
    private const val PAUSE_HOUR_MS = 60 * 60_000L
    private const val BRAND_RED = 0xFFE5252A.toInt()

    fun ensureChannels(context: Context, text: MonitorText?) {
        val manager = NotificationManagerCompat.from(context)
        manager.createNotificationChannel(
            NotificationChannelCompat.Builder(MONITOR_CHANNEL, NotificationManagerCompat.IMPORTANCE_LOW)
                .setName(text?.monitorChannel ?: appName(context))
                .setShowBadge(false)
                .build(),
        )
        manager.createNotificationChannel(
            NotificationChannelCompat.Builder(ALERTS_CHANNEL, NotificationManagerCompat.IMPORTANCE_HIGH)
                .setName(text?.alertsChannel ?: appName(context))
                .build(),
        )
        manager.createNotificationChannel(
            NotificationChannelCompat.Builder(DISTANCE_CHANNEL, NotificationManagerCompat.IMPORTANCE_HIGH)
                .setName(text?.distanceChannel ?: appName(context))
                .build(),
        )
    }

    /**
     * "Watching 2 TAGGITs", shown for as long as the service runs. [problem] (Bluetooth
     * or location off) replaces the usual text while it can't listen.
     */
    fun ongoing(context: Context, config: MonitorConfig?, problem: String?): Notification {
        val text = config?.text
        return NotificationCompat.Builder(context, MONITOR_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_taggit)
            .setColor(BRAND_RED)
            .setContentTitle(text?.watchingTitle ?: appName(context))
            .setContentText(problem ?: text?.watchingBody)
            .setOngoing(true)
            .setSilent(true)
            .setShowWhen(false)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(openApp(context))
            .build()
    }

    @SuppressLint("MissingPermission") // checked by canNotify
    fun updateOngoing(context: Context, config: MonitorConfig?, problem: String?) {
        if (!canNotify(context)) return
        NotificationManagerCompat.from(context)
            .notify(ONGOING_ID, ongoing(context, config, problem))
    }

    /** "Keys is out of range", with a button to the place it was last heard when known. */
    @SuppressLint("MissingPermission") // checked by canNotify
    fun showAlert(
        context: Context,
        tag: MonitoredTag,
        text: MonitorText,
        lastHeardMs: Long,
        location: Location?,
    ) {
        if (!canNotify(context)) return
        val builder = NotificationCompat.Builder(context, ALERTS_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_taggit)
            .setColor(BRAND_RED)
            .setContentTitle(tag.alertTitle)
            .setContentText(text.alertBody)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text.alertBody))
            .setWhen(lastHeardMs)
            .setShowWhen(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            // Replacing a distance alert for the same tag doesn't buzz again.
            .setOnlyAlertOnce(true)
            .setContentIntent(openApp(context))
        if (location != null) {
            builder.addAction(0, text.showLocation, openMap(context, tag.id, location))
        }
        NotificationManagerCompat.from(context).notify(tag.id, ALERT_ID, builder.build())
    }

    /**
     * "Keys is more than 5 m away". Same slot as the out-of-range alert: one
     * notification per tag and departure.
     */
    @SuppressLint("MissingPermission") // checked by canNotify
    fun showDistanceAlert(
        context: Context,
        tag: MonitoredTag,
        text: MonitorText,
        atMs: Long,
        location: Location?,
    ) {
        if (!canNotify(context)) return
        val builder = NotificationCompat.Builder(context, DISTANCE_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_taggit)
            .setColor(BRAND_RED)
            .setContentTitle(tag.distanceTitle)
            .setContentText(text.distanceBody)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text.distanceBody))
            .setWhen(atMs)
            .setShowWhen(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(openApp(context))
        if (location != null) {
            builder.addAction(0, text.showLocation, openMap(context, tag.id, location))
        }
        builder.addAction(0, text.pauseHour, pauseTag(context, tag.id))
        NotificationManagerCompat.from(context).notify(tag.id, ALERT_ID, builder.build())
    }

    /**
     * Monitoring couldn't continue without the app (after a reboot, an update, or
     * Android stopping it): tapping opens TAGGIT, which starts it again.
     */
    @SuppressLint("MissingPermission") // checked by canNotify
    fun showPaused(context: Context, text: MonitorText) {
        if (!canNotify(context)) return
        val notification = NotificationCompat.Builder(context, MONITOR_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_taggit)
            .setColor(BRAND_RED)
            .setContentTitle(text.pausedTitle)
            .setContentText(text.pausedBody)
            .setAutoCancel(true)
            .setContentIntent(openApp(context))
            .build()
        NotificationManagerCompat.from(context).notify(PAUSED_ID, notification)
    }

    fun cancelPaused(context: Context) {
        NotificationManagerCompat.from(context).cancel(PAUSED_ID)
    }

    fun cancelAlert(context: Context, tagId: String) {
        NotificationManagerCompat.from(context).cancel(tagId, ALERT_ID)
    }

    private fun canNotify(context: Context): Boolean =
        NotificationManagerCompat.from(context).areNotificationsEnabled() &&
            (
                Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                    ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
                    PackageManager.PERMISSION_GRANTED
                )

    private fun openApp(context: Context): PendingIntent {
        val intent = (
            context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent()
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    /** Same link as googleMapsUrl() in lib/core/utils/external_links.dart. */
    private fun openMap(context: Context, tagId: String, location: Location): PendingIntent {
        val uri = Uri.parse(
            "https://www.google.com/maps/search/?api=1&query=${location.latitude},${location.longitude}",
        )
        val intent = Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return PendingIntent.getActivity(
            context,
            tagId.hashCode(),
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun pauseTag(context: Context, tagId: String): PendingIntent {
        val intent = Intent(context, MonitorActionReceiver::class.java)
            .setAction(MonitorActionReceiver.ACTION_PAUSE)
            .putExtra(MonitorActionReceiver.EXTRA_TAG_ID, tagId)
            .putExtra(MonitorActionReceiver.EXTRA_FOR_MS, PAUSE_HOUR_MS)
        return PendingIntent.getBroadcast(
            context,
            tagId.hashCode(),
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun appName(context: Context): String =
        context.applicationInfo.loadLabel(context.packageManager).toString()
}
