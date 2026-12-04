package com.taggit.taggit.monitor

/**
 * Decides when a watched tag counts as out of range. Plain logic, unit-tested
 * without Bluetooth: [TagMonitorService] feeds it sightings and the clock.
 *
 * - A tag is armed by its first sighting, so a TAGGIT left at home doesn't
 *   alert every time monitoring starts.
 * - An armed tag unheard for [alertAfterMs] is reported once.
 * - Hearing it again re-arms it ([heard] returns true so the alert can be cleared).
 * - While Bluetooth or location is off nothing can be heard, so silence counts
 *   for nothing; when it's back every tag gets a fresh [alertAfterMs] to be heard.
 * - A suspended tag (the app is connected to it, or it is being calibrated; a
 *   connected beacon stops advertising) is treated the same way, on its own.
 */
class RangeTracker(private val alertAfterMs: Long) {
    private class TagState(
        var lastHeardMs: Long,
        var reported: Boolean = false,
        var suspendedUntilMs: Long = Long.MIN_VALUE,
    )

    private val tags = HashMap<String, TagState>()
    private var paused = false
    private var resumedAtMs = Long.MIN_VALUE

    /** Records a sighting. True if the tag had been reported out of range. */
    fun heard(id: String, nowMs: Long): Boolean {
        val state = tags[id]
        if (state == null) {
            tags[id] = TagState(nowMs)
            return false
        }
        state.lastHeardMs = maxOf(state.lastHeardMs, nowMs)
        val wasReported = state.reported
        state.reported = false
        return wasReported
    }

    /** Tags that have just gone [alertAfterMs] without being heard. Each is reported once. */
    fun newlySilent(nowMs: Long): List<String> {
        if (paused) return emptyList()
        return tags.filter { (_, state) ->
            !state.reported && nowMs >= state.suspendedUntilMs && nowMs >= deadline(state)
        }
            .map { (id, state) ->
                state.reported = true
                id
            }
    }

    /** When the next armed tag would go silent, or null if none is armed. */
    fun nextDeadline(): Long? {
        if (paused) return null
        return tags.values.filter { !it.reported }.minOfOrNull(::deadline)
    }

    fun lastHeard(id: String): Long? = tags[id]?.lastHeardMs

    /** Bluetooth went off. */
    fun pause() {
        paused = true
    }

    /** Bluetooth is back on. */
    fun resume(nowMs: Long) {
        paused = false
        resumedAtMs = nowMs
    }

    /**
     * Ignores [id]'s silence until [untilMs]; afterwards it gets a fresh
     * [alertAfterMs] to be heard.
     */
    fun suspend(id: String, untilMs: Long) {
        val state = tags[id] ?: return
        state.suspendedUntilMs = maxOf(state.suspendedUntilMs, untilMs)
    }

    /** Stops tracking tags that are no longer watched. */
    fun retainOnly(ids: Set<String>) {
        tags.keys.retainAll(ids)
    }

    private fun deadline(state: TagState): Long =
        maxOf(state.lastHeardMs, resumedAtMs, state.suspendedUntilMs) + alertAfterMs
}
