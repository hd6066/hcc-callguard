package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StrictModePolicyTest {

    @Test
    fun enablingProtectionInStrictMode_needsWarning() {
        assertTrue(
            StrictModePolicy.becomesActive(
                wasEnabled = false, wasMode = ProtectionMode.STRICT,
                nowEnabled = true, nowMode = ProtectionMode.STRICT
            )
        )
    }

    @Test
    fun switchingToStrictWhileEnabled_needsWarning() {
        assertTrue(
            StrictModePolicy.becomesActive(
                wasEnabled = true, wasMode = ProtectionMode.SMART,
                nowEnabled = true, nowMode = ProtectionMode.STRICT
            )
        )
    }

    @Test
    fun switchingToStrictWhileDisabled_needsNoWarningYet() {
        assertFalse(
            StrictModePolicy.becomesActive(
                wasEnabled = false, wasMode = ProtectionMode.SMART,
                nowEnabled = false, nowMode = ProtectionMode.STRICT
            )
        )
    }

    @Test
    fun alreadyStrictAndActive_needsNoWarning() {
        assertFalse(
            StrictModePolicy.becomesActive(
                wasEnabled = true, wasMode = ProtectionMode.STRICT,
                nowEnabled = true, nowMode = ProtectionMode.STRICT
            )
        )
    }

    @Test
    fun turningProtectionOffOrUsingSmart_needsNoWarning() {
        assertFalse(
            StrictModePolicy.becomesActive(
                wasEnabled = true, wasMode = ProtectionMode.STRICT,
                nowEnabled = false, nowMode = ProtectionMode.STRICT
            )
        )
        assertFalse(
            StrictModePolicy.becomesActive(
                wasEnabled = false, wasMode = ProtectionMode.SMART,
                nowEnabled = true, nowMode = ProtectionMode.SMART
            )
        )
    }
}
