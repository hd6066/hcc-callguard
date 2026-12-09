package `in`.hariom.callguard.features.history

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn

@HiltViewModel
class HistoryViewModel @Inject constructor(
    blockedCalls: BlockedCallRepository,
    private val whitelist: TrustedNumbersRepository,
    private val blacklist: BlockedNumbersRepository
) : ViewModel() {

    val calls: StateFlow<List<BlockedCall>> = blockedCalls.observeRecent(100)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    suspend fun addToWhitelist(number: String): SaveResult = whitelist.add(number, "", false)

    suspend fun addToBlacklist(number: String): SaveResult = blacklist.add(number, "", false)
}
