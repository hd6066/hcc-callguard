package `in`.hariom.callguard.features.dashboard

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import java.time.LocalDate
import java.time.ZoneId
import javax.inject.Inject
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.stateIn

data class DashboardStats(
    val blockedToday: Int = 0,
    val totalBlocked: Int = 0,
    val trusted: Int = 0
)

@OptIn(ExperimentalCoroutinesApi::class)
@HiltViewModel
class DashboardViewModel @Inject constructor(
    blockedCalls: BlockedCallRepository,
    rules: NumberRuleRepository
) : ViewModel() {

    /** Re-evaluated every minute so "today" rolls over at midnight. */
    private val startOfToday = flow {
        while (true) {
            emit(LocalDate.now().atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli())
            delay(60_000)
        }
    }.distinctUntilChanged()

    val stats: StateFlow<DashboardStats> = combine(
        startOfToday.flatMapLatest { blockedCalls.observeCountSince(it) },
        blockedCalls.observeTotalCount(),
        rules.observeTrustedCount()
    ) { today, total, trusted ->
        DashboardStats(blockedToday = today, totalBlocked = total, trusted = trusted)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), DashboardStats())

    val recent: StateFlow<List<BlockedCall>> = blockedCalls.observeRecent(3)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())
}
