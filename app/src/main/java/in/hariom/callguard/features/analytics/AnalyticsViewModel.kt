package `in`.hariom.callguard.features.analytics

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.analytics.AnalyticsCalculator
import `in`.hariom.callguard.domain.analytics.ChartBucket
import `in`.hariom.callguard.domain.analytics.ChartGranularity
import `in`.hariom.callguard.domain.analytics.ReasonCount
import `in`.hariom.callguard.domain.analytics.TopNumber
import `in`.hariom.callguard.domain.model.DateRange
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.AnalyticsRepository
import java.time.ZoneId
import javax.inject.Inject
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn

data class AnalyticsUiState(
    val loaded: Boolean = false,
    val total: Int = 0,
    val today: Int = 0,
    val last7Days: Int = 0,
    val last30Days: Int = 0,
    val range: DateRange = DateRange.ALL,
    val granularity: ChartGranularity = ChartGranularity.DAILY,
    val rangeTotal: Int = 0,
    val reasons: List<ReasonCount> = emptyList(),
    val strictCount: Int = 0,
    val smartCount: Int = 0,
    val hiddenCount: Int = 0,
    val topNumbers: List<TopNumber> = emptyList(),
    val chart: List<ChartBucket> = emptyList()
)

@OptIn(ExperimentalCoroutinesApi::class)
@HiltViewModel
class AnalyticsViewModel @Inject constructor(
    private val repository: AnalyticsRepository
) : ViewModel() {

    private val range = MutableStateFlow(DateRange.ALL)
    private val granularity = MutableStateFlow(ChartGranularity.DAILY)

    /** "Now" moves forward every minute so today, 7 days and the chart stay current. */
    private val ticker = flow {
        while (true) {
            emit(System.currentTimeMillis())
            delay(60_000)
        }
    }

    private data class Selection(val now: Long, val range: DateRange, val granularity: ChartGranularity)
    private data class Summary(val total: Int, val today: Int, val last7: Int, val last30: Int)
    private data class Details(
        val reasons: List<ReasonCount>,
        val strict: Int,
        val smart: Int,
        val hidden: Int,
        val top: List<TopNumber>
    )

    val state: StateFlow<AnalyticsUiState> = combine(ticker, range, granularity) { now, selectedRange, selectedGranularity ->
        Selection(now, selectedRange, selectedGranularity)
    }.flatMapLatest { selection ->
        val now = selection.now
        val zone = ZoneId.systemDefault()

        val summary = combine(
            repository.observeTotal(),
            repository.observeSince(DateRange.TODAY.sinceMillis(now, zone)),
            repository.observeSince(DateRange.LAST_7_DAYS.sinceMillis(now, zone)),
            repository.observeSince(DateRange.LAST_30_DAYS.sinceMillis(now, zone))
        ) { total, today, week, month -> Summary(total, today, week, month) }

        val since = selection.range.sinceMillis(now, zone)
        val details = combine(
            repository.observeReasonCounts(since),
            repository.observeModeCounts(since),
            repository.observeHiddenCount(since),
            repository.observeTopNumbers(since, TOP_LIMIT)
        ) { reasons, modes, hidden, top ->
            Details(
                reasons = reasons,
                strict = modes.filter { it.mode == ProtectionMode.STRICT }.sumOf { it.count },
                smart = modes.filter { it.mode == ProtectionMode.SMART }.sumOf { it.count },
                hidden = hidden,
                top = top
            )
        }

        val chart = repository
            .observeTimestamps(AnalyticsCalculator.chartStartMillis(selection.granularity, now, zone))
            .map { AnalyticsCalculator.buckets(it, selection.granularity, now, zone) }

        combine(summary, details, chart) { s, d, c ->
            AnalyticsUiState(
                loaded = true,
                total = s.total,
                today = s.today,
                last7Days = s.last7,
                last30Days = s.last30,
                range = selection.range,
                granularity = selection.granularity,
                rangeTotal = d.reasons.sumOf { it.count },
                reasons = d.reasons,
                strictCount = d.strict,
                smartCount = d.smart,
                hiddenCount = d.hidden,
                topNumbers = d.top,
                chart = c
            )
        }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), AnalyticsUiState())

    fun setRange(value: DateRange) {
        range.value = value
    }

    fun setGranularity(value: ChartGranularity) {
        granularity.value = value
    }

    private companion object {
        const val TOP_LIMIT = 5
    }
}
