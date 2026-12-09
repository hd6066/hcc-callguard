package `in`.hariom.callguard.features.protection

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class SmartRulesViewModel @Inject constructor(
    private val repository: SmartRulesRepository
) : ViewModel() {

    val rules: StateFlow<SmartRules> = repository.rules
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SmartRules())

    fun setBlacklistEnabled(enabled: Boolean) = update { it.copy(blacklistEnabled = enabled) }

    fun setWhitelistEnabled(enabled: Boolean) = update { it.copy(whitelistEnabled = enabled) }

    fun setBlockUnknownCallers(enabled: Boolean) = update { it.copy(blockUnknownCallers = enabled) }

    fun setListPriority(priority: ListPriority) = update { it.copy(listPriority = priority) }

    /** Every change is saved immediately; rules are never changed by anything but the user. */
    private fun update(transform: (SmartRules) -> SmartRules) {
        viewModelScope.launch { repository.set(transform(repository.get())) }
    }
}
