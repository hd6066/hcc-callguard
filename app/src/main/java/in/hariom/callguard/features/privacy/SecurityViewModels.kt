package `in`.hariom.callguard.features.privacy

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.app.NotificationManagerCompat
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.data.backup.BackupFileManager
import `in`.hariom.callguard.data.update.ApkInstaller
import `in`.hariom.callguard.domain.model.ScreeningRoleStatus
import `in`.hariom.callguard.domain.repository.DataCounts
import `in`.hariom.callguard.domain.repository.DataManagementRepository
import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.security.PinManager
import `in`.hariom.callguard.domain.security.PinPolicy
import `in`.hariom.callguard.domain.security.SecuritySettings
import `in`.hariom.callguard.domain.security.VerifyResult
import `in`.hariom.callguard.domain.security.message
import `in`.hariom.callguard.permissions.NotificationAccessChecker
import `in`.hariom.callguard.permissions.PermissionChecker
import `in`.hariom.callguard.security.AppLockController
import `in`.hariom.callguard.security.BiometricAuthenticator
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class SecurityViewModel @Inject constructor(
    private val repository: SecurityRepository,
    private val pinManager: PinManager,
    private val appLock: AppLockController,
    private val biometric: BiometricAuthenticator
) : ViewModel() {

    val settings: StateFlow<SecuritySettings> = repository.settings
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SecuritySettings())

    fun biometricAvailable(): Boolean = biometric.isAvailable()

    /** Returns a message when the lock could not be turned on, or null once it is on. */
    suspend fun enableLock(pin: String, confirm: String): String? {
        if (pin != confirm) return "The two PINs do not match."
        pinManager.setPin(pin)?.let { return it }
        repository.setLockEnabled(true)
        appLock.markUnlocked()
        return null
    }

    suspend fun changePin(current: String, pin: String, confirm: String): String? {
        val check = pinManager.verify(current)
        check.message(System.currentTimeMillis())?.let { return it }
        if (pin != confirm) return "The two new PINs do not match."
        return pinManager.setPin(pin)
    }

    suspend fun disableLock(current: String): String? {
        val check = pinManager.verify(current)
        check.message(System.currentTimeMillis())?.let { return it }
        repository.setLockEnabled(false)
        repository.setBiometricEnabled(false)
        pinManager.clear()
        return null
    }

    fun authenticateBiometric(context: Context, onSuccess: () -> Unit) {
        biometric.authenticate(
            context = context,
            title = "Turn on fingerprint or face unlock",
            negativeText = "Cancel",
            onSuccess = onSuccess,
            onFallback = { }
        )
    }

    fun setBiometricEnabled(enabled: Boolean) {
        viewModelScope.launch { repository.setBiometricEnabled(enabled) }
    }

    fun setAutoLock(seconds: Int) {
        viewModelScope.launch { repository.setAutoLockSeconds(seconds) }
    }

    fun setHideInRecents(enabled: Boolean) {
        viewModelScope.launch { repository.setHideInRecents(enabled) }
    }

    fun lockNow() = appLock.lockNow()

    val pinRulesHint: String = "Use ${PinPolicy.MIN_LENGTH} to ${PinPolicy.MAX_LENGTH} digits."
}

enum class PermissionId { CONTACTS, CALL_SCREENING, NOTIFICATION_ACCESS, NOTIFICATIONS, INSTALL_UPDATES }

data class PermissionItem(
    val id: PermissionId,
    val title: String,
    val purpose: String,
    val granted: Boolean
)

@HiltViewModel
class PermissionStatusViewModel @Inject constructor(
    @ApplicationContext private val context: Context,
    private val permissions: PermissionChecker,
    private val notificationAccess: NotificationAccessChecker,
    private val installer: ApkInstaller
) : ViewModel() {

    private val _items = MutableStateFlow(compute())
    val items: StateFlow<List<PermissionItem>> = _items.asStateFlow()

    fun refresh() {
        _items.value = compute()
    }

    fun unknownSourcesIntent(): Intent = installer.unknownSourcesIntent()

    private fun compute(): List<PermissionItem> = listOf(
        PermissionItem(
            PermissionId.CONTACTS,
            "Contacts",
            "Lets Strict mode tell saved contacts from unknown callers. Read on this device only.",
            permissions.isContactsGranted()
        ),
        PermissionItem(
            PermissionId.CALL_SCREENING,
            "Call screening app",
            "Android only passes incoming calls to the app you choose as call screening app.",
            permissions.screeningRoleStatus() == ScreeningRoleStatus.HELD
        ),
        PermissionItem(
            PermissionId.NOTIFICATION_ACCESS,
            "Notification access",
            "Only needed for the optional WhatsApp feature. Only WhatsApp notifications are looked at.",
            notificationAccess.isEnabled()
        ),
        PermissionItem(
            PermissionId.NOTIFICATIONS,
            "Notifications",
            "Lets the app tell you when Strict protection is paused.",
            NotificationManagerCompat.from(context).areNotificationsEnabled()
        ),
        PermissionItem(
            PermissionId.INSTALL_UPDATES,
            "Install updates",
            "Needed only to install an app update you chose to download.",
            installer.canInstall()
        )
    )
}

@HiltViewModel
class DataViewModel @Inject constructor(
    private val repository: DataManagementRepository,
    private val files: BackupFileManager
) : ViewModel() {

    val counts: StateFlow<DataCounts> = repository.observeCounts()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), DataCounts())

    suspend fun exportTo(uri: Uri): Boolean = files.writeText(uri, repository.exportPersonalData())

    suspend fun clearHistory() = repository.clearHistory()

    suspend fun deleteEverything() = repository.deleteEverything()
}
