package com.taggit.taggit.monitor

/**
 * Keeps scan starts under Android's limit (5 per 30 s per app, after which
 * starts fail without any error). Time is [android.os.SystemClock.elapsedRealtime].
 */
class StartQuota(private val maxStarts: Int, private val windowMs: Long) {
    private val starts = ArrayDeque<Long>()

    /** How long to wait before the next start is allowed; 0 if now. */
    fun waitMs(nowMs: Long): Long {
        while (starts.isNotEmpty() && nowMs - starts.first() >= windowMs) starts.removeFirst()
        return if (starts.size < maxStarts) 0 else starts.first() + windowMs - nowMs
    }

    fun started(nowMs: Long) {
        starts.addLast(nowMs)
    }
}
