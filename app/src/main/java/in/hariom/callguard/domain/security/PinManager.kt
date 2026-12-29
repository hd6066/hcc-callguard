package `in`.hariom.callguard.domain.security

import java.security.SecureRandom
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Sets and checks the app PIN. The PIN itself is never stored or logged. What is stored is
 * HMAC(keystore key, PBKDF2(PIN, random salt)), so copying the app's files is not enough to
 * try PINs offline. Wrong tries cause growing delays, and no guess is checked during a delay.
 */
@Singleton
class PinManager(
    private val store: PinStore,
    private val pepper: Pepper,
    private val clock: () -> Long,
    private val iterations: Int
) {
    @Inject
    constructor(store: PinStore, pepper: Pepper) : this(store, pepper, System::currentTimeMillis, DEFAULT_ITERATIONS)

    /** Returns a message when the PIN cannot be set, or null once it is stored. */
    suspend fun setPin(pin: String): String? {
        PinPolicy.validate(pin)?.let { return it }
        return try {
            val salt = ByteArray(SALT_BYTES).also { SecureRandom().nextBytes(it) }
            val hash = pepper.apply(PinHasher.derive(pin, salt, iterations))
            store.writePin(StoredPin(salt, hash, iterations))
            store.writeAttempts(AttemptState(0, 0L))
            null
        } catch (error: Exception) {
            "Secure storage is not available on this device, so a PIN cannot be set."
        }
    }

    suspend fun verify(pin: String): VerifyResult {
        val now = clock()
        val attempts = store.readAttempts()
        if (attempts.lockedUntilMillis > now) return VerifyResult.LockedOut(attempts.lockedUntilMillis)

        val stored = store.readPin() ?: return VerifyResult.NotSet
        val matches = try {
            val derived = pepper.apply(PinHasher.derive(pin, stored.salt, stored.iterations))
            PinHasher.sameBytes(derived, stored.hash)
        } catch (error: Exception) {
            return VerifyResult.Error
        }

        if (matches) {
            store.writeAttempts(AttemptState(0, 0L))
            return VerifyResult.Success
        }
        val failures = attempts.failures + 1
        val until = PinLockout.lockedUntil(failures, now)
        store.writeAttempts(AttemptState(failures, until))
        return VerifyResult.Wrong(failures, until)
    }

    /** Until when wrong tries are being refused, or 0. */
    suspend fun lockedUntil(): Long = store.readAttempts().lockedUntilMillis

    suspend fun clear() {
        store.clearPin()
        store.writeAttempts(AttemptState(0, 0L))
    }

    private companion object {
        const val DEFAULT_ITERATIONS = 120_000
        const val SALT_BYTES = 16
    }
}
