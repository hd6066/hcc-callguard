package `in`.hariom.callguard.security

import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.security.AutoLockPolicy
import `in`.hariom.callguard.domain.security.PinManager
import `in`.hariom.callguard.domain.security.SecuritySettings
import `in`.hariom.callguard.domain.security.VerifyResult
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn

/**
 * Whether the app screens may be shown right now. The unlocked state lives only in memory, so
 * a new start of the app always asks again. This protects opening the app; call screening runs
 * in separate services and is not affected.
 */
@Singleton
class AppLockController @Inject constructor(
    private val repository: SecurityRepository,
    private val pinManager: PinManager
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    /** Null until the saved settings have been read. */
    val settings: StateFlow<SecuritySettings?> =
        repository.settings.stateIn(scope, SharingStarted.Eagerly, null)

    private val _unlocked = MutableStateFlow(false)
    val unlocked: StateFlow<Boolean> = _unlocked.asStateFlow()

    /** True once the app screens have been shown, so a later unlock can skip the splash. */
    @Volatile
    var hasShownContent: Boolean = false

    private var backgroundedAtMillis: Long? = null

    fun onBackground(nowMillis: Long) {
        backgroundedAtMillis = nowMillis
    }

    fun onForeground(nowMillis: Long) {
        val since = backgroundedAtMillis
        backgroundedAtMillis = null
        val current = settings.value ?: return
        if (current.lockEnabled && _unlocked.value && since != null &&
            AutoLockPolicy.shouldLock(current.autoLockSeconds, since, nowMillis)
        ) {
            _unlocked.value = false
        }
    }

    fun lockNow() {
        _unlocked.value = false
    }

    fun markUnlocked() {
        _unlocked.value = true
    }

    suspend fun lockedUntil(): Long = pinManager.lockedUntil()

    suspend fun unlockWithPin(pin: String): VerifyResult {
        val result = pinManager.verify(pin)
        when (result) {
            VerifyResult.Success -> markUnlocked()
            VerifyResult.NotSet -> {
                // The lock is on but no PIN exists: the saved state is broken, so do not trap the user.
                repository.setLockEnabled(false)
                repository.setBiometricEnabled(false)
                markUnlocked()
            }
            else -> Unit
        }
        return result
    }
}
