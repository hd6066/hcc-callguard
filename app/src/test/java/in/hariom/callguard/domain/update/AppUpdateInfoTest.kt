package `in`.hariom.callguard.domain.update

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppUpdateInfoTest {

    private fun info(code: Long) = AppUpdateInfo(code, "1.0", "https://x", "a".repeat(64), "")

    @Test
    fun higherVersionCode_isNewer() {
        assertTrue(info(8).isNewerThan(7))
    }

    @Test
    fun sameOrLowerVersionCode_isNotNewer() {
        assertFalse(info(7).isNewerThan(7))
        assertFalse(info(6).isNewerThan(7))
    }
}
