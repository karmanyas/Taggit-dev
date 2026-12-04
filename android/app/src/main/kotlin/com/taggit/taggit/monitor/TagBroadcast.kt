package com.taggit.taggit.monitor

/**
 * One advertisement from a watched tag: what the background monitor needs
 * for presence and distance.
 */
data class TagSighting(
    val id: String,
    val rssi: Int,
    val atMs: Long,
    /** The RSSI the tag says a receiver sees at 1 m, if it announces one. */
    val announcedRssiAt1m: Int? = null,
)

/**
 * Reads what a tag announces about itself. Mirrors `TagBroadcast.parse` in
 * lib/features/devices/domain/proximity.dart: keep the two identical.
 */
object TagBroadcast {
    const val MOKO_INFO_SERVICE = "0000feab-0000-1000-8000-00805f9b34fb"
    const val EDDYSTONE_SERVICE = "0000feaa-0000-1000-8000-00805f9b34fb"

    /**
     * [serviceData] by lower-case 128-bit UUID; [manufacturerData] payloads
     * without their company id. In order of preference: TAGGIT hardware's
     * MOKO info frame (0x40), an Eddystone UID/URL frame, an iBeacon.
     */
    fun rssiAt1m(serviceData: Map<String, ByteArray>, manufacturerData: List<ByteArray>): Int? {
        val moko = serviceData[MOKO_INFO_SERVICE]
        if (moko != null && moko.size >= 5 && unsigned(moko[0]) == 0x40) {
            // MOKO calls this "RSSI@0m", but TAGGITs send -65 dBm with a 0 dBm
            // radio: a 1 m figure. A real 0 m (Eddystone) figure is ~40 dB
            // higher, so values from -45 up are converted.
            val ranging = moko[1].toInt()
            return plausible(if (ranging >= -45) ranging - 41 else ranging)
        }
        val eddystone = serviceData[EDDYSTONE_SERVICE]
        if (eddystone != null && eddystone.size >= 2 &&
            (unsigned(eddystone[0]) == 0x00 || unsigned(eddystone[0]) == 0x10)
        ) {
            return plausible(eddystone[1].toInt() - 41)
        }
        for (payload in manufacturerData) {
            if (payload.size >= 23 && unsigned(payload[0]) == 0x02 && unsigned(payload[1]) == 0x15) {
                return plausible(payload[22].toInt())
            }
        }
        return null
    }

    private fun unsigned(byte: Byte) = byte.toInt() and 0xFF

    private fun plausible(rssi: Int): Int? = if (rssi in -100..-30) rssi else null
}
