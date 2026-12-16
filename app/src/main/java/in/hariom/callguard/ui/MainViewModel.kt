package `in`.hariom.callguard.ui

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.workers.AutomationScheduler
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn

/** Activity-level state: only what the app theme needs. */
@HiltViewModel
class MainViewModel @Inject constructor(
    settings: SettingsRepository,
    automationScheduler: AutomationScheduler
) : ViewModel() {

    init {
        // Recovers from any missed or delayed schedule change each time the app opens.
        automationScheduler.requestReconcile()
    }

    val themeMode: StateFlow<ThemeMode> = settings.themeMode.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = ThemeMode.SYSTEM
    )

    val accentColor: StateFlow<AccentColor> = settings.accentColor.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = AccentColor.BLUE
    )
}
