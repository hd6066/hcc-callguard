package `in`.hariom.callguard.features.whatsapp

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.WhatsAppSettings
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
import `in`.hariom.callguard.domain.whatsapp.WhatsAppNotificationClassifier
import `in`.hariom.callguard.permissions.NotificationAccessChecker
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class WhatsAppViewModel @Inject constructor(
    private val repository: WhatsAppSettingsRepository,
    private val accessChecker: NotificationAccessChecker
) : ViewModel() {

    val settings: StateFlow<WhatsAppSettings> = repository.settings
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), WhatsAppSettings())

    fun accessEnabled(): Boolean = accessChecker.isEnabled()

    fun setEnabled(enabled: Boolean) {
        viewModelScope.launch { repository.setEnabled(enabled) }
    }

    fun setHideMessages(enabled: Boolean) {
        viewModelScope.launch { repository.setHideMessages(enabled) }
    }

    fun setDeclineCalls(enabled: Boolean) {
        viewModelScope.launch { repository.setDeclineCalls(enabled) }
    }

    /** Returns false when the text holds no usable word. */
    fun saveKeywords(text: String): Boolean {
        if (WhatsAppNotificationClassifier.parseKeywords(text).isEmpty()) return false
        viewModelScope.launch { repository.setDeclineKeywords(text) }
        return true
    }
}
