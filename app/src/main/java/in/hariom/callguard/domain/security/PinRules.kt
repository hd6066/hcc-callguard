package `in`.hariom.callguard.domain.security

import java.security.MessageDigest
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

object PinPolicy {
    const val MIN_LENGTH = 4
    const val MAX_LENGTH = 8

    /** Returns a message for the user, or null when the PIN is acceptable. */
    fun validate(pin: String): String? = when {
        pin.length !in MIN_LENGTH..MAX_LENGTH || !pin.all { it in '0'..'9' } ->
            "Use $MIN_LENGTH to $MAX_LENGTH digits."
        pin.toSet().size == 1 -> "Do not repeat the same digit."
        isStraightRun(pin) -> "Do not use a straight run of digits such as 1234."
        else -> null
    }

    private fun isStraightRun(pin: String): Boolean {
        val steps = pin.zipWithNext { a, b -> b - a }
        return steps.all { it == 1 } || steps.all { it == -1 }
    }
}

object PinLockout {
    private const val FREE_FAILURES = 4

    fun delayMillis(failures: Int): Long = when {
        failures <= FREE_FAILURES -> 0L
        failures == 5 -> 30_000L
        failures == 6 -> 60_000L
        failures == 7 -> 300_000L
        else -> 900_000L
    }

    fun lockedUntil(failures: Int, nowMillis: Long): Long {
        val delay = delayMillis(failures)
        return if (delay == 0L) 0L else nowMillis + delay
    }

    fun triesLeftBeforeLockout(failures: Int): Int = (FREE_FAILURES + 1 - failures).coerceAtLeast(0)
}

object AutoLockPolicy {
    /** A clock that moved backwards locks, to stay on the safe side. */
    fun shouldLock(autoLockSeconds: Int, backgroundedAtMillis: Long, nowMillis: Long): Boolean {
        if (nowMillis < backgroundedAtMillis) return true
        return nowMillis - backgroundedAtMillis >= autoLockSeconds * 1000L
    }
}

object PinHasher {
    const val HASH_BITS = 256

    fun derive(pin: String, salt: ByteArray, iterations: Int): ByteArray {
        val spec = PBEKeySpec(pin.toCharArray(), salt, iterations, HASH_BITS)
        try {
            return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
        } finally {
            spec.clearPassword()
        }
    }

    fun sameBytes(a: ByteArray, b: ByteArray): Boolean = MessageDigest.isEqual(a, b)
}

/** Plain-language text for a failed unlock attempt. Null means it worked. */
fun VerifyResult.message(nowMillis: Long): String? = when (this) {
    VerifyResult.Success -> null
    is VerifyResult.Wrong ->
        if (lockedUntilMillis > nowMillis) {
            "Wrong PIN. Try again in ${secondsUntil(lockedUntilMillis, nowMillis)} seconds."
        } else {
            "Wrong PIN. ${PinLockout.triesLeftBeforeLockout(failures)} tries left before a short lockout."
        }
    is VerifyResult.LockedOut ->
        "Too many wrong tries. Try again in ${secondsUntil(untilMillis, nowMillis)} seconds."
    VerifyResult.NotSet -> "No PIN is set."
    VerifyResult.Error ->
        "Secure storage is not working. If this keeps happening, clear this app's data in Android settings."
}

private fun secondsUntil(untilMillis: Long, nowMillis: Long): Long =
    ((untilMillis - nowMillis).coerceAtLeast(0L) + 999) / 1000
