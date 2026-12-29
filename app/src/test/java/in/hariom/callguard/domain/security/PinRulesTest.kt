package `in`.hariom.callguard.domain.security

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PinRulesTest {

    @Test
    fun goodPins_areAccepted() {
        listOf("4829", "1357", "135790", "90817263").forEach { assertNull(it, PinPolicy.validate(it)) }
    }

    @Test
    fun badLengthOrCharacters_areRefused() {
        listOf("", "123", "123456789", "12a4", "12 4", "١٢٣٤").forEach {
            assertNotNull("should refuse \"$it\"", PinPolicy.validate(it))
        }
    }

    @Test
    fun repeatedDigitsAndStraightRuns_areRefused() {
        listOf("0000", "1111", "999999", "1234", "4321", "123456", "98765432").forEach {
            assertNotNull("should refuse $it", PinPolicy.validate(it))
        }
        assertNull(PinPolicy.validate("1243"))
    }

    @Test
    fun lockoutGrowsWithWrongTries() {
        assertEquals(0L, PinLockout.delayMillis(1))
        assertEquals(0L, PinLockout.delayMillis(4))
        assertEquals(30_000L, PinLockout.delayMillis(5))
        assertEquals(60_000L, PinLockout.delayMillis(6))
        assertEquals(300_000L, PinLockout.delayMillis(7))
        assertEquals(900_000L, PinLockout.delayMillis(8))
        assertEquals(900_000L, PinLockout.delayMillis(50))
    }

    @Test
    fun lockedUntil_isNowPlusDelay_orZero() {
        assertEquals(0L, PinLockout.lockedUntil(3, 1_000L))
        assertEquals(31_000L, PinLockout.lockedUntil(5, 1_000L))
    }

    @Test
    fun triesLeft_countsDownToTheLockout() {
        assertEquals(4, PinLockout.triesLeftBeforeLockout(1))
        assertEquals(1, PinLockout.triesLeftBeforeLockout(4))
        assertEquals(0, PinLockout.triesLeftBeforeLockout(5))
        assertEquals(0, PinLockout.triesLeftBeforeLockout(9))
    }

    @Test
    fun autoLock_waitsForTheChosenTime() {
        val left = 1_000L
        assertTrue(AutoLockPolicy.shouldLock(0, left, left))
        assertFalse(AutoLockPolicy.shouldLock(30, left, left + 29_999))
        assertTrue(AutoLockPolicy.shouldLock(30, left, left + 30_000))
        assertFalse(AutoLockPolicy.shouldLock(300, left, left + 120_000))
    }

    @Test
    fun autoLock_locksWhenTheClockWentBackwards() {
        assertTrue(AutoLockPolicy.shouldLock(900, 10_000L, 5_000L))
    }

    @Test
    fun hashing_isRepeatable_saltedAndSensitiveToEveryDigit() {
        val salt = ByteArray(16) { it.toByte() }
        val other = ByteArray(16) { (it + 1).toByte() }
        val a = PinHasher.derive("4829", salt, 1_000)
        assertEquals(32, a.size)
        assertTrue(PinHasher.sameBytes(a, PinHasher.derive("4829", salt, 1_000)))
        assertFalse(PinHasher.sameBytes(a, PinHasher.derive("4828", salt, 1_000)))
        assertFalse(PinHasher.sameBytes(a, PinHasher.derive("4829", other, 1_000)))
        assertFalse(PinHasher.sameBytes(a, PinHasher.derive("4829", salt, 1_001)))
    }

    @Test
    fun messages_tellTheUserWhatHappened() {
        val now = 100_000L
        assertNull(VerifyResult.Success.message(now))
        assertTrue(VerifyResult.Wrong(2, 0L).message(now)!!.contains("3 tries left"))
        assertTrue(VerifyResult.Wrong(5, now + 30_000).message(now)!!.contains("30 seconds"))
        assertTrue(VerifyResult.LockedOut(now + 61_000).message(now)!!.contains("61 seconds"))
        assertTrue(VerifyResult.Error.message(now)!!.contains("clear this app's data"))
    }
}
