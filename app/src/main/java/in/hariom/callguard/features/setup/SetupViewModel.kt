package `in`.hariom.callguard.features.setup

import android.content.Intent
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ContactsPermissionStatus
import `in`.hariom.callguard.domain.model.ProtectionReadiness
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.permissions.PermissionChecker
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class SetupViewModel @Inject constructor(
    private val permissionChecker: PermissionChecker,
    private val settings: SettingsRepository
) : ViewModel() {

    private val showRationale = MutableStateFlow(false)
    private val refreshTick = MutableStateFlow(0)

    val readiness: StateFlow<ProtectionReadiness> = combine(
        settings.contactsPermissionRequested,
        showRationale,
        refreshTick
    ) { requestedBefore, rationale, _ ->
        compute(requestedBefore, rationale)
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = compute(requestedBefore = false, rationale = false)
    )

    /** Re-reads the real permission and role state, for example after returning from Settings. */
    fun refresh(shouldShowRationale: Boolean) {
        showRationale.value = shouldShowRationale
        refreshTick.value = refreshTick.value + 1
    }

    fun onContactsResult(shouldShowRationale: Boolean) {
        viewModelScope.launch {
            settings.setContactsPermissionRequested(true)
            refresh(shouldShowRationale)
        }
    }

    fun roleRequestIntent(): Intent? = permissionChecker.createRoleRequestIntent()

    private fun compute(requestedBefore: Boolean, rationale: Boolean) = ProtectionReadiness(
        contacts = ContactsPermissionStatus.resolve(
            granted = permissionChecker.isContactsGranted(),
            requestedBefore = requestedBefore,
            shouldShowRationale = rationale
        ),
        role = permissionChecker.screeningRoleStatus()
    )
}
