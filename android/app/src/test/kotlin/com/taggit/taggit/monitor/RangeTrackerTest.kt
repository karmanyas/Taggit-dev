package com.taggit.taggit.monitor

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RangeTrackerTest {
    private val minute = 60_000L
    private val tracker = RangeTracker(alertAfterMs = minute)

    @Test
    fun `a tag never heard is not armed`() {
        assertEquals(emptyList<String>(), tracker.newlySilent(10 * minute))
        assertNull(tracker.nextDeadline())
    }

    @Test
    fun `a heard tag is reported once after the silence window`() {
        tracker.heard("A", 0)
        assertEquals(minute, tracker.nextDeadline())
        assertEquals(emptyList<String>(), tracker.newlySilent(minute - 1))
        assertEquals(listOf("A"), tracker.newlySilent(minute))
        assertEquals(emptyList<String>(), tracker.newlySilent(5 * minute))
        assertNull(tracker.nextDeadline())
    }

    @Test
    fun `each sighting pushes the deadline back`() {
        tracker.heard("A", 0)
        tracker.heard("A", 50_000)
        assertEquals(emptyList<String>(), tracker.newlySilent(minute))
        assertEquals(50_000 + minute, tracker.nextDeadline())
    }

    @Test
    fun `hearing a reported tag again re-arms it`() {
        tracker.heard("A", 0)
        tracker.newlySilent(minute)
        assertTrue(tracker.heard("A", 2 * minute))
        assertFalse(tracker.heard("A", 2 * minute + 1))
        assertEquals(listOf("A"), tracker.newlySilent(3 * minute + 1))
    }

    @Test
    fun `nothing goes silent while bluetooth is off, and the window restarts after`() {
        tracker.heard("A", 0)
        tracker.pause()
        assertEquals(emptyList<String>(), tracker.newlySilent(10 * minute))
        assertNull(tracker.nextDeadline())

        tracker.resume(10 * minute)
        assertEquals(emptyList<String>(), tracker.newlySilent(10 * minute + 1))
        assertEquals(listOf("A"), tracker.newlySilent(11 * minute))
        assertEquals(0L, tracker.lastHeard("A"))
    }

    @Test
    fun `the earliest deadline among tags is next`() {
        tracker.heard("A", 0)
        tracker.heard("B", 30_000)
        assertEquals(minute, tracker.nextDeadline())
        assertEquals(listOf("A"), tracker.newlySilent(minute))
        assertEquals(30_000 + minute, tracker.nextDeadline())
    }

    @Test
    fun `a suspended tag's silence doesn't count until it ends`() {
        tracker.heard("A", 0)
        tracker.suspend("A", 5 * minute)
        assertEquals(emptyList<String>(), tracker.newlySilent(3 * minute))
        assertEquals(6 * minute, tracker.nextDeadline())
        assertEquals(emptyList<String>(), tracker.newlySilent(6 * minute - 1))
        assertEquals(listOf("A"), tracker.newlySilent(6 * minute))
    }

    @Test
    fun `tags no longer watched are forgotten`() {
        tracker.heard("A", 0)
        tracker.heard("B", 0)
        tracker.retainOnly(setOf("B"))
        assertEquals(listOf("B"), tracker.newlySilent(minute))
        assertNull(tracker.lastHeard("A"))
    }
}
