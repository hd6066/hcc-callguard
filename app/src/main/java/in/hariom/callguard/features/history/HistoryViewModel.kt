package `in`.hariom.callguard.features.history

import android.net.Uri
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.data.export.CsvExporter
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.model.DateRange
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import javax.inject.Inject
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class HistoryUiState(
    val loaded: Boolean = false,
    val calls: List<BlockedCall> = emptyList(),
    val matchingCount: Int = 0,
    val totalCount: Int = 0,
    val filter: BlockedCallFilter = BlockedCallFilter()
)

data class UnblockResult(val removedFromBlacklist: Boolean, val whitelist: SaveResult)

@OptIn(ExperimentalCoroutinesApi::class)
@HiltViewModel
class HistoryViewModel @Inject constructor(
    private val blockedCalls: BlockedCallRepository,
    private val whitelist: TrustedNumbersRepository,
    private val blacklist: BlockedNumbersRepository,
    private val exporter: CsvExporter
) : ViewModel() {

    private val filter = MutableStateFlow(BlockedCallFilter())

    val uiState: StateFlow<HistoryUiState> = filter.flatMapLatest { current ->
        combine(
            blockedCalls.observeFiltered(current, DISPLAY_LIMIT),
            blockedCalls.observeFilteredCount(current),
            blockedCalls.observeTotalCount()
        ) { calls, matching, total ->
            HistoryUiState(
                loaded = true,
                calls = calls,
                matchingCount = matching,
                totalCount = total,
                filter = current
            )
        }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), HistoryUiState())

    fun setQuery(text: String) = filter.update { it.copy(query = text) }

    fun setDateRange(range: DateRange) = filter.update { it.copy(dateRange = range) }

    fun toggleReason(reason: DecisionReason) = filter.update {
        it.copy(reasons = if (reason in it.reasons) it.reasons - reason else it.reasons + reason)
    }

    fun setNumber(number: String?) = filter.update { it.copy(number = number) }

    fun setNewestFirst(newestFirst: Boolean) = filter.update { it.copy(newestFirst = newestFirst) }

    fun clearFilters() = filter.update { BlockedCallFilter(newestFirst = it.newestFirst) }

    fun delete(id: Long) {
        viewModelScope.launch { blockedCalls.delete(id) }
    }

    fun clearAll() {
        viewModelScope.launch { blockedCalls.clearAll() }
    }

    suspend fun addToWhitelist(number: String): SaveResult = whitelist.add(number, "", false)

    suspend fun addToBlacklist(number: String): SaveResult = blacklist.add(number, "", false)

    /** Takes the number off the blacklist and puts it on the whitelist, so it rings in every mode. */
    suspend fun unblock(number: String): UnblockResult {
        val removed = blacklist.removeNumber(number)
        return UnblockResult(removed, whitelist.add(number, "", false))
    }

    /** Exports everything the current filters match, in the current order. */
    suspend fun export(uri: Uri): Boolean =
        exporter.write(uri, blockedCalls.getFiltered(filter.value))

    private companion object {
        const val DISPLAY_LIMIT = 1_000
    }
}
