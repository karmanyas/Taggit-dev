package com.taggit.taggit.monitor

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Same cases as the Dart `TagBroadcast` tests in test/features/devices/distance_test.dart. */
class TagBroadcastTest {
    private fun bytes(vararg values: Int) = ByteArray(values.size) { values[it].toByte() }

    /** The info frame a real TAGGIT (MOKO BeaconX Pro) sends. */
    private val realFrame = bytes(
        0x40, 0xBF, 0x0A, 0x0A, 0xC4, 0x00, 0x01,
        0xE1, 0xFB, 0xF8, 0xCA, 0x8F, 0x82, 0x11, 0x00,
    )

    @Test
    fun `reads a TAGGIT's own calibration`() {
        assertEquals(-65, TagBroadcast.rssiAt1m(mapOf(TagBroadcast.MOKO_INFO_SERVICE to realFrame), emptyList()))
    }

    @Test
    fun `a 0 m figure is converted to 1 m`() {
        val frame = bytes(0x40, 0xEC, 0x0A, 0x0B, 0xB8) // -20
        assertEquals(-61, TagBroadcast.rssiAt1m(mapOf(TagBroadcast.MOKO_INFO_SERVICE to frame), emptyList()))
    }

    @Test
    fun `Eddystone UID frames give their 0 m power minus 41 dB`() {
        val uid = bytes(0x00, 0xEE, *IntArray(16))
        assertEquals(-18 - 41, TagBroadcast.rssiAt1m(mapOf(TagBroadcast.EDDYSTONE_SERVICE to uid), emptyList()))
    }

    @Test
    fun `iBeacon gives its measured power at 1 m`() {
        val ibeacon = bytes(0x02, 0x15, *IntArray(20), 0xC5)
        assertEquals(-59, TagBroadcast.rssiAt1m(emptyMap(), listOf(ibeacon)))
    }

    @Test
    fun `nothing announced, or nonsense, is null`() {
        assertNull(TagBroadcast.rssiAt1m(emptyMap(), emptyList()))
        val silly = bytes(0x40, 0x81, 0x0A, 0x0A, 0xC4) // -127
        assertNull(TagBroadcast.rssiAt1m(mapOf(TagBroadcast.MOKO_INFO_SERVICE to silly), emptyList()))
    }
}
