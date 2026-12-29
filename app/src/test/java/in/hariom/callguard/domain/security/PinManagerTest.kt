package `in`.hariom.callguard.domain.security

import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PinManagerTest {

    private class FakeStore : PinStore {
        var pin: StoredPin? = null
        var attempts = AttemptState(0, 0L)
        override suspend fun readPin() = pin
        override suspend fun writePin(pin: StoredPin) {
            this.pin = pin
        }
        override suspend fun clearPin() {
            pin = null
        }
        override suspend fun readAttempts() = attempts
        override suspend fun writeAttempts(state: AttemptState) {
            attempts = state
        }
    }

    /** XORs with a fixed byte: different from the identity, and cheap. */
    private class FakePepper(var broken: Boolean = false) : Pepper {
        override fun apply(data: ByteArray): ByteArray {
            if (broken) throw IllegalStateException("keystore unavailable")
            return ByteArray(data.size) { (data[it].toInt() xor 0x5A).toByte() }
        }
    }

    private class Setup(
        val store: FakeStore = FakeStore(),
        val pepper: FakePepper = FakePepper(),
        var now: Long = 1_000_000L
    ) {
        val manager = PinManager(store, pepper, { now }, 1_000)
    }

    private fun run(block: suspend () -> Unit) = runBlocking { block() }

    @Test
    fun aValidPin_isStored_withoutTheDigits() = run {
        val s = Setup()
        assertNull(s.manager.setPin("4829"))
        val stored = s.store.pin!!
        assertEquals(16, stored.salt.size)
        assertEquals(32, stored.hash.size)
        assertFalse(stored.hash.contentEquals("4829".toByteArray()))
    }

    @Test
    fun weakOrMalformedPins_areRefusedAndNothingIsStored() = run {
        val s = Setup()
        assertNotNull(s.manager.setPin("1234"))
        assertNotNull(s.manager.setPin("12"))
        assertNull(s.store.pin)
    }

    @Test
    fun theRightPin_unlocks_andClearsEarlierFailures() = run {
        val s = Setup()
        s.manager.setPin("4829")
        s.manager.verify("0000")
        assertEquals(VerifyResult.Success, s.manager.verify("4829"))
        assertEquals(AttemptState(0, 0L), s.store.attempts)
    }

    @Test
    fun aWrongPin_isRefused_andCounted() = run {
        val s = Setup()
        s.manager.setPin("4829")
        val result = s.manager.verify("4828") as VerifyResult.Wrong
        assertEquals(1, result.failures)
        assertEquals(0L, result.lockedUntilMillis)
    }

    @Test
    fun fiveWrongTries_startALockout_thatAlsoRefusesTheRightPin() = run {
        val s = Setup()
        s.manager.setPin("4829")
        repeat(4) { s.manager.verify("0001") }
        val fifth = s.manager.verify("0001") as VerifyResult.Wrong
        assertEquals(s.now + 30_000, fifth.lockedUntilMillis)

        s.now += 10_000
        assertTrue(s.manager.verify("4829") is VerifyResult.LockedOut)

        s.now += 20_001
        assertEquals(VerifyResult.Success, s.manager.verify("4829"))
    }

    @Test
    fun theDelayGrowsWithEachFurtherFailure() = run {
        val s = Setup()
        s.manager.setPin("4829")
        repeat(5) { s.manager.verify("0001") }
        s.now += 31_000
        val sixth = s.manager.verify("0001") as VerifyResult.Wrong
        assertEquals(s.now + 60_000, sixth.lockedUntilMillis)
    }

    @Test
    fun withoutAPin_thereIsNothingToVerify() = run {
        assertEquals(VerifyResult.NotSet, Setup().manager.verify("4829"))
    }

    @Test
    fun clearing_removesThePinAndTheFailures() = run {
        val s = Setup()
        s.manager.setPin("4829")
        repeat(6) { s.manager.verify("0001") }
        s.manager.clear()
        assertNull(s.store.pin)
        assertEquals(AttemptState(0, 0L), s.store.attempts)
    }

    @Test
    fun ifTheKeystoreFails_thePinIsNotSetInAWeakerWay() = run {
        val s = Setup(pepper = FakePepper(broken = true))
        assertNotNull(s.manager.setPin("4829"))
        assertNull(s.store.pin)
    }

    @Test
    fun ifTheKeystoreFailsLater_verifyReportsAnErrorInsteadOfUnlocking() = run {
        val s = Setup()
        s.manager.setPin("4829")
        s.pepper.broken = true
        assertEquals(VerifyResult.Error, s.manager.verify("4829"))
    }

    @Test
    fun aStoredHash_isBoundToThePepper() = run {
        val s = Setup()
        s.manager.setPin("4829")
        val stored = s.store.pin!!
        val withoutPepper = PinHasher.derive("4829", stored.salt, stored.iterations)
        assertFalse(withoutPepper.contentEquals(stored.hash))
    }
}
