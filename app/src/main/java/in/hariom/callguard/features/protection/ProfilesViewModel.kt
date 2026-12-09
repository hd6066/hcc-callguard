package `in`.hariom.callguard.features.protection

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ProfileSaveResult
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.repository.ProfileRepository
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class ProfilesViewModel @Inject constructor(
    private val profiles: ProfileRepository,
    private val settings: SettingsRepository,
    private val smartRules: SmartRulesRepository
) : ViewModel() {

    val all: StateFlow<List<ProtectionProfile>> = profiles.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    /** Saves the mode and Smart rules that are active right now under [name]. */
    suspend fun saveCurrent(name: String): ProfileSaveResult =
        profiles.save(name, settings.protectionMode.first(), smartRules.get())

    /**
     * Applies the profile's Smart rules, then asks [onApplyMode] to switch the mode so the
     * Strict warning still appears when it should. The ON/OFF switch is never touched.
     */
    fun apply(profile: ProtectionProfile, onApplyMode: (ProtectionMode) -> Unit) {
        viewModelScope.launch {
            smartRules.set(profile.rules)
            onApplyMode(profile.mode)
        }
    }

    fun delete(id: Long) {
        viewModelScope.launch { profiles.delete(id) }
    }
}
