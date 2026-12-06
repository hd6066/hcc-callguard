package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ProtectionModeTest {

    @Test
    fun fromName_returnsMatchingMode() {
        assertEquals(ProtectionMode.STRICT, ProtectionMode.fromName("STRICT"))
        assertEquals(ProtectionMode.SMART, ProtectionMode.fromName("SMART"))
    }

    @Test
    fun fromName_invalidFallsBackToSmart() {
        assertEquals(ProtectionMode.SMART, ProtectionMode.fromName(null))
        assertEquals(ProtectionMode.SMART, ProtectionMode.fromName("strict"))
    }
}
