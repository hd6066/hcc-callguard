package `in`.hariom.callguard.features.protection

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.StrictModePolicy
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class ProtectionUiState(
    val enabled: Boolean = false,
    val mode: ProtectionMode = ProtectionMode.SMART,
    val pendingStrictWarning: Boolean = false
)

@HiltViewModel
class ProtectionViewModel @Inject constructor(
    private val settings: SettingsRepository
) : ViewModel() {

    private val pending = MutableStateFlow<Pair<Boolean, ProtectionMode>?>(null)

    val uiState: StateFlow<ProtectionUiState> = combine(
        settings.protectionEnabled,
        settings.protectionMode,
        pending
    ) { enabled, mode, pendingChange ->
        ProtectionUiState(enabled, mode, pendingChange != null)
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = ProtectionUiState()
    )

    fun setEnabled(enabled: Boolean) = request(enabled, uiState.value.mode)

    fun setMode(mode: ProtectionMode) = request(uiState.value.enabled, mode)

    /** Sets both values in one decision, so the Strict warning sees the final combination. */
    fun setProtection(enabled: Boolean, mode: ProtectionMode) = request(enabled, mode)

    fun confirmPending() {
        pending.value?.let { (enabled, mode) -> apply(enabled, mode) }
        pending.value = null
    }

    fun dismissPending() {
        pending.value = null
    }

    private fun request(enabled: Boolean, mode: ProtectionMode) {
        val current = uiState.value
        if (StrictModePolicy.becomesActive(current.enabled, current.mode, enabled, mode)) {
            pending.value = enabled to mode
        } else {
            apply(enabled, mode)
        }
    }

    private fun apply(enabled: Boolean, mode: ProtectionMode) {
        viewModelScope.launch {
            settings.setProtectionMode(mode)
            settings.setProtectionEnabled(enabled)
        }
    }
}
