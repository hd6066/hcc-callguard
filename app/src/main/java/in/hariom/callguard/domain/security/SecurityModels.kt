package `in`.hariom.callguard.domain.security

data class SecuritySettings(
    val lockEnabled: Boolean = false,
    val biometricEnabled: Boolean = false,
    val autoLockSeconds: Int = 60,
    val hideInRecents: Boolean = false
)

object AutoLockOptions {
    /** Seconds after leaving the app, with the text shown to the user. 0 means immediately. */
    val OPTIONS: List<Pair<Int, String>> = listOf(
        0 to "Immediately",
        30 to "30 seconds",
        60 to "1 minute",
        300 to "5 minutes",
        900 to "15 minutes"
    )
}

class StoredPin(val salt: ByteArray, val hash: ByteArray, val iterations: Int)

data class AttemptState(val failures: Int, val lockedUntilMillis: Long)

/** Adds a secret that never leaves the device on top of the PIN hash. */
interface Pepper {
    fun apply(data: ByteArray): ByteArray
}

interface PinStore {
    suspend fun readPin(): StoredPin?
    suspend fun writePin(pin: StoredPin)
    suspend fun clearPin()
    suspend fun readAttempts(): AttemptState
    suspend fun writeAttempts(state: AttemptState)
}

sealed interface VerifyResult {
    data object Success : VerifyResult
    data class Wrong(val failures: Int, val lockedUntilMillis: Long) : VerifyResult
    data class LockedOut(val untilMillis: Long) : VerifyResult
    data object NotSet : VerifyResult
    data object Error : VerifyResult
}
