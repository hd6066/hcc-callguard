#!/usr/bin/env bash
# HCC CALLGUARD - Phase 8 generator (Dashboard Analytics).
# Run from the repo root (~/hcc-callguard) after the Phase 7 build has passed.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/domain/automation" ]; then
  echo "ERROR: Phase 7 files not found. Run phase7.sh first, inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/domain/analytics" ]; then
  echo "ERROR: Phase 8 already applied. Not overwriting."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

# ---- Safety gate: the previous work must be pushed and its CI build must have passed.
# Set SKIP_CI_CHECK=1 to bypass (for example when gh is not logged in).
if [ "${SKIP_CI_CHECK:-0}" != "1" ]; then
  if ! command -v gh >/dev/null 2>&1; then
    echo "ERROR: gh not found. Install it or run: SKIP_CI_CHECK=1 bash phase8.sh"; exit 1
  fi
  # The generator scripts you copied into the repo do not count as changes.
  if [ -n "$(git status --porcelain -- . ':(exclude)*.sh')" ]; then
    echo "ERROR: you have uncommitted changes. Commit and push them, wait for a green build, then retry."; exit 1
  fi
  HEAD_SHA="$(git rev-parse HEAD)"
  LAST="$(gh run list --workflow "Android Debug APK" --branch main --limit 1 \
          --json headSha,conclusion -q '.[0] | "\(.headSha) \(.conclusion)"' 2>/dev/null || true)"
  if [ "$LAST" != "$HEAD_SHA success" ]; then
    echo "ERROR: the latest build does not show success for your latest commit."
    echo "  latest commit : $HEAD_SHA"
    echo "  latest CI run : ${LAST:-unknown}"
    echo "Push your latest commit, wait for a green build (gh run watch), then run this again."
    echo "If you are sure, bypass with: SKIP_CI_CHECK=1 bash phase8.sh"
    exit 1
  fi
fi

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

PYREP='
import sys
path = sys.argv[1]
spec = sys.stdin.read()
parts = spec.split("\n@@@@\n")
if len(parts) != 2:
    sys.exit("ERROR: bad replacement spec for " + path)
old = parts[0].strip("\n")
new = parts[1].rstrip("\n")
text = open(path).read()
n = text.count(old)
if n != 1:
    sys.exit("ERROR: expected exactly 1 match in " + path + " but found " + str(n) + " for: " + old[:70])
open(path, "w").write(text.replace(old, new))
'
rep() { python3 -c "$PYREP" "$1"; }

sed -i 's/?.toIntOrNull() ?: 10$/?.toIntOrNull() ?: 11/; s/?: "0.10.0"$/?: "0.11.0"/' app/build.gradle.kts

# ================================================================ EDITS TO EXISTING FILES
# ---- DAO: aggregate queries (no schema change, so no migration is needed)
rep $B/database/dao/BlockedCallDao.kt <<'EOF'
    @Query("DELETE FROM blocked_calls WHERE id = :id")
@@@@
    @Query(
        "SELECT reason AS reason, COUNT(*) AS total FROM blocked_calls " +
            "WHERE timestamp >= :fromMillis GROUP BY reason ORDER BY total DESC"
    )
    fun observeReasonCounts(fromMillis: Long): Flow<List<ReasonCountRow>>

    @Query(
        "SELECT mode AS mode, COUNT(*) AS total FROM blocked_calls " +
            "WHERE timestamp >= :fromMillis GROUP BY mode"
    )
    fun observeModeCounts(fromMillis: Long): Flow<List<ModeCountRow>>

    @Query("SELECT COUNT(*) FROM blocked_calls WHERE timestamp >= :fromMillis AND number IS NULL")
    fun observeHiddenCount(fromMillis: Long): Flow<Int>

    @Query(
        "SELECT number AS number, MAX(contact_name) AS contactName, COUNT(*) AS total, " +
            "MAX(timestamp) AS lastTimestamp FROM blocked_calls " +
            "WHERE timestamp >= :fromMillis AND number IS NOT NULL " +
            "GROUP BY number ORDER BY total DESC, lastTimestamp DESC LIMIT :limit"
    )
    fun observeTopNumbers(fromMillis: Long, limit: Int): Flow<List<TopNumberRow>>

    @Query("SELECT timestamp FROM blocked_calls WHERE timestamp >= :fromMillis ORDER BY timestamp ASC")
    fun observeTimestamps(fromMillis: Long): Flow<List<Long>>

    @Query("DELETE FROM blocked_calls WHERE id = :id")
EOF

# ---- DI binding
rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
@@@@
import `in`.hariom.callguard.data.analytics.AnalyticsRepositoryImpl
import `in`.hariom.callguard.domain.repository.AnalyticsRepository
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    abstract fun bindProtectionController(impl: ProtectionControllerImpl): ProtectionController
@@@@
    abstract fun bindProtectionController(impl: ProtectionControllerImpl): ProtectionController

    @Binds
    @Singleton
    abstract fun bindAnalyticsRepository(impl: AnalyticsRepositoryImpl): AnalyticsRepository
EOF

# ---- Dashboard: a real 7-day preview instead of the empty placeholder
rep $B/features/dashboard/DashboardViewModel.kt <<'EOF'
import `in`.hariom.callguard.domain.model.BlockedCall
@@@@
import `in`.hariom.callguard.domain.analytics.AnalyticsCalculator
import `in`.hariom.callguard.domain.analytics.ChartBucket
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.repository.AnalyticsRepository
import kotlinx.coroutines.flow.map
EOF

rep $B/features/dashboard/DashboardViewModel.kt <<'EOF'
    rules: NumberRuleRepository
) : ViewModel() {
@@@@
    rules: NumberRuleRepository,
    analytics: AnalyticsRepository
) : ViewModel() {
EOF

rep $B/features/dashboard/DashboardViewModel.kt <<'EOF'
    val recent: StateFlow<List<BlockedCall>> = blockedCalls.observeRecent(3)
@@@@
    /** Blocked calls per day for the last 7 days, for the Statistics preview. */
    val weekly: StateFlow<List<ChartBucket>> = startOfToday.flatMapLatest { _ ->
        val now = System.currentTimeMillis()
        val zone = ZoneId.systemDefault()
        analytics
            .observeTimestamps(AnalyticsCalculator.dailyStartMillis(WEEK_DAYS, now, zone))
            .map { AnalyticsCalculator.dailyBuckets(it, WEEK_DAYS, now, zone) }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val recent: StateFlow<List<BlockedCall>> = blockedCalls.observeRecent(3)
EOF

rep $B/features/dashboard/DashboardViewModel.kt <<'EOF'
data class DashboardStats(
@@@@
private const val WEEK_DAYS = 7

data class DashboardStats(
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
import `in`.hariom.callguard.ui.components.BlockedCallRow
@@@@
import `in`.hariom.callguard.ui.components.BarChart
import `in`.hariom.callguard.ui.components.BlockedCallRow
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
    val recent by dashboardViewModel.recent.collectAsStateWithLifecycle()
@@@@
    val recent by dashboardViewModel.recent.collectAsStateWithLifecycle()
    val weekly by dashboardViewModel.weekly.collectAsStateWithLifecycle()
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
                EmptyState(
                    icon = Icons.Filled.BarChart,
                    title = "No statistics yet",
                    description = "Charts appear here once HCC CALLGUARD has blocked calls."
                )
@@@@
                if (weekly.sumOf { it.count } == 0) {
                    EmptyState(
                        icon = Icons.Filled.BarChart,
                        title = "Nothing blocked in the last 7 days",
                        description = "Charts appear here once HCC CALLGUARD has blocked calls."
                    )
                } else {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text("Blocked per day, last 7 days", style = MaterialTheme.typography.titleMedium)
                        BarChart(
                            buckets = weekly,
                            description = "Bar chart of blocked calls per day for the last 7 days, " +
                                "${weekly.sumOf { it.count }} in total"
                        )
                    }
                }
EOF

rep README.md <<'EOF'
may delay background work (battery saver, Doze). Analytics and backup screens show empty
states until their phases are built.
@@@@
may delay background work (battery saver, Doze).
**Phase 8: analytics.** The Analytics tab and the Dashboard preview are calculated from the
blocked calls stored on the device: today, last 7 days, last 30 days and all-time totals, a
daily, weekly or monthly chart, the share of each blocking reason, Strict versus Smart, and
the most frequently blocked numbers, with a date filter. Nothing is estimated; with no data a
section says so. Allowed calls and WhatsApp notifications are not counted. The backup screen
shows an empty state until its phase is built.
EOF

rep CHANGELOG.md <<'EOF'
## [0.10.0] - Phase 7
@@@@
## [0.11.0] - Phase 8

### Added
- Analytics tab built from real data: totals for today, 7 days, 30 days and all time.
- Daily (14 days), weekly (8 weeks) and monthly (6 months) bar chart, bucketed in your
  own time zone.
- Blocking reasons with counts and shares, Strict versus Smart, hidden numbers, and the five
  most frequently blocked numbers, filtered by All time, Today, 7 days or 30 days.
- Dashboard Statistics preview shows the last 7 days instead of a placeholder.
- Aggregation done in SQL (GROUP BY) on indexed columns; no schema change.
- Unit tests for the bucketing, time zone handling and percentages.

### Notes
- Only calls blocked on this device are counted. Nothing is estimated or filled in.

## [0.10.0] - Phase 7
EOF

# ================================================================ DOMAIN
w $B/domain/analytics/AnalyticsModels.kt <<'EOF'
package `in`.hariom.callguard.domain.analytics

import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ProtectionMode

data class ReasonCount(val reason: DecisionReason, val count: Int)

data class ModeCount(val mode: ProtectionMode, val count: Int)

data class TopNumber(
    val number: String,
    val contactName: String?,
    val count: Int,
    val lastMillis: Long
)

enum class ChartGranularity {
    DAILY,
    WEEKLY,
    MONTHLY
}

/** One bar of a chart. [startMillis] is the start of the day, week or month it stands for. */
data class ChartBucket(
    val label: String,
    val startMillis: Long,
    val count: Int
)
EOF

w $B/domain/analytics/AnalyticsCalculator.kt <<'EOF'
package `in`.hariom.callguard.domain.analytics

import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.time.temporal.TemporalAdjusters

/**
 * Groups call times into chart bars using the phone's own time zone, so "today" and "this
 * week" mean what they mean to the user. Every bar in the range is present, with a real zero
 * where nothing was blocked.
 */
object AnalyticsCalculator {

    const val DAILY_DAYS = 14
    const val WEEKLY_WEEKS = 8
    const val MONTHLY_MONTHS = 6

    fun percent(part: Int, total: Int): Int =
        if (total <= 0) 0 else Math.round(part * 100f / total)

    /** The earliest moment the chart for [granularity] needs data from. */
    fun chartStartMillis(granularity: ChartGranularity, nowMillis: Long, zone: ZoneId): Long {
        val first = when (granularity) {
            ChartGranularity.DAILY -> firstDay(DAILY_DAYS, nowMillis, zone)
            ChartGranularity.WEEKLY -> firstWeek(nowMillis, zone)
            ChartGranularity.MONTHLY -> firstMonth(nowMillis, zone)
        }
        return first.atStartOfDay(zone).toInstant().toEpochMilli()
    }

    fun buckets(
        timestamps: List<Long>,
        granularity: ChartGranularity,
        nowMillis: Long,
        zone: ZoneId
    ): List<ChartBucket> = when (granularity) {
        ChartGranularity.DAILY -> dailyBuckets(timestamps, DAILY_DAYS, nowMillis, zone)
        ChartGranularity.WEEKLY -> weeklyBuckets(timestamps, nowMillis, zone)
        ChartGranularity.MONTHLY -> monthlyBuckets(timestamps, nowMillis, zone)
    }

    fun dailyStartMillis(days: Int, nowMillis: Long, zone: ZoneId): Long =
        firstDay(days, nowMillis, zone).atStartOfDay(zone).toInstant().toEpochMilli()

    fun dailyBuckets(timestamps: List<Long>, days: Int, nowMillis: Long, zone: ZoneId): List<ChartBucket> {
        val first = firstDay(days, nowMillis, zone)
        val counts = IntArray(days)
        timestamps.forEach { timestamp ->
            val index = ChronoUnit.DAYS.between(first, dateOf(timestamp, zone)).toInt()
            if (index in 0 until days) counts[index]++
        }
        return (0 until days).map { index ->
            val date = first.plusDays(index.toLong())
            ChartBucket(date.dayOfMonth.toString(), startOf(date, zone), counts[index])
        }
    }

    private fun weeklyBuckets(timestamps: List<Long>, nowMillis: Long, zone: ZoneId): List<ChartBucket> {
        val first = firstWeek(nowMillis, zone)
        val counts = IntArray(WEEKLY_WEEKS)
        timestamps.forEach { timestamp ->
            val index = (ChronoUnit.DAYS.between(first, dateOf(timestamp, zone)) / 7).toInt()
            if (index in 0 until WEEKLY_WEEKS) counts[index]++
        }
        val format = DateTimeFormatter.ofPattern("d MMM")
        return (0 until WEEKLY_WEEKS).map { index ->
            val date = first.plusWeeks(index.toLong())
            ChartBucket(format.format(date), startOf(date, zone), counts[index])
        }
    }

    private fun monthlyBuckets(timestamps: List<Long>, nowMillis: Long, zone: ZoneId): List<ChartBucket> {
        val first = firstMonth(nowMillis, zone)
        val counts = IntArray(MONTHLY_MONTHS)
        timestamps.forEach { timestamp ->
            val index = ChronoUnit.MONTHS.between(first, dateOf(timestamp, zone).withDayOfMonth(1)).toInt()
            if (index in 0 until MONTHLY_MONTHS) counts[index]++
        }
        val format = DateTimeFormatter.ofPattern("MMM")
        return (0 until MONTHLY_MONTHS).map { index ->
            val date = first.plusMonths(index.toLong())
            ChartBucket(format.format(date), startOf(date, zone), counts[index])
        }
    }

    private fun today(nowMillis: Long, zone: ZoneId): LocalDate = dateOf(nowMillis, zone)

    private fun firstDay(days: Int, nowMillis: Long, zone: ZoneId): LocalDate =
        today(nowMillis, zone).minusDays(days - 1L)

    private fun firstWeek(nowMillis: Long, zone: ZoneId): LocalDate =
        today(nowMillis, zone)
            .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
            .minusWeeks(WEEKLY_WEEKS - 1L)

    private fun firstMonth(nowMillis: Long, zone: ZoneId): LocalDate =
        today(nowMillis, zone).withDayOfMonth(1).minusMonths(MONTHLY_MONTHS - 1L)

    private fun dateOf(millis: Long, zone: ZoneId): LocalDate =
        Instant.ofEpochMilli(millis).atZone(zone).toLocalDate()

    private fun startOf(date: LocalDate, zone: ZoneId): Long =
        date.atStartOfDay(zone).toInstant().toEpochMilli()
}
EOF

w $B/domain/repository/AnalyticsRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.analytics.ModeCount
import `in`.hariom.callguard.domain.analytics.ReasonCount
import `in`.hariom.callguard.domain.analytics.TopNumber
import kotlinx.coroutines.flow.Flow

/** Read-only statistics over the blocked calls stored on this device. */
interface AnalyticsRepository {
    fun observeTotal(): Flow<Int>
    fun observeSince(sinceMillis: Long): Flow<Int>
    fun observeReasonCounts(sinceMillis: Long): Flow<List<ReasonCount>>
    fun observeModeCounts(sinceMillis: Long): Flow<List<ModeCount>>
    fun observeHiddenCount(sinceMillis: Long): Flow<Int>
    fun observeTopNumbers(sinceMillis: Long, limit: Int): Flow<List<TopNumber>>
    fun observeTimestamps(sinceMillis: Long): Flow<List<Long>>
}
EOF

# ================================================================ DATA
w $B/database/dao/AnalyticsRows.kt <<'EOF'
package `in`.hariom.callguard.database.dao

/** Result rows of the aggregate queries. Column aliases in the SQL match these names. */
data class ReasonCountRow(val reason: String, val total: Int)

data class ModeCountRow(val mode: String, val total: Int)

data class TopNumberRow(
    val number: String,
    val contactName: String?,
    val total: Int,
    val lastTimestamp: Long
)
EOF

w $B/data/analytics/AnalyticsRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.analytics

import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.domain.analytics.ModeCount
import `in`.hariom.callguard.domain.analytics.ReasonCount
import `in`.hariom.callguard.domain.analytics.TopNumber
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.AnalyticsRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class AnalyticsRepositoryImpl @Inject constructor(
    private val dao: BlockedCallDao
) : AnalyticsRepository {

    override fun observeTotal(): Flow<Int> = dao.observeTotal()

    override fun observeSince(sinceMillis: Long): Flow<Int> = dao.observeSince(sinceMillis)

    override fun observeReasonCounts(sinceMillis: Long): Flow<List<ReasonCount>> =
        dao.observeReasonCounts(sinceMillis).map { rows ->
            rows.map { ReasonCount(DecisionReason.fromName(it.reason), it.total) }
        }

    override fun observeModeCounts(sinceMillis: Long): Flow<List<ModeCount>> =
        dao.observeModeCounts(sinceMillis).map { rows ->
            rows.map { ModeCount(ProtectionMode.fromName(it.mode), it.total) }
        }

    override fun observeHiddenCount(sinceMillis: Long): Flow<Int> = dao.observeHiddenCount(sinceMillis)

    override fun observeTopNumbers(sinceMillis: Long, limit: Int): Flow<List<TopNumber>> =
        dao.observeTopNumbers(sinceMillis, limit).map { rows ->
            rows.map { TopNumber(it.number, it.contactName, it.total, it.lastTimestamp) }
        }

    override fun observeTimestamps(sinceMillis: Long): Flow<List<Long>> =
        dao.observeTimestamps(sinceMillis)
}
EOF

# ================================================================ UI
w $B/ui/components/BarChart.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.domain.analytics.ChartBucket

/**
 * A simple bar chart built from ordinary composables, so it scales with large text and is read
 * aloud as one summary ([description]) instead of bar by bar. Heights are relative to the
 * largest bar; an empty bar is a real zero.
 */
@Composable
fun BarChart(
    buckets: List<ChartBucket>,
    description: String,
    modifier: Modifier = Modifier,
    barAreaHeight: Dp = 100.dp
) {
    val largest = buckets.maxOfOrNull { it.count } ?: 0
    val barColor = MaterialTheme.colorScheme.primary
    val emptyColor = MaterialTheme.colorScheme.outline.copy(alpha = 0.3f)

    Row(
        modifier = modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { contentDescription = description },
        horizontalArrangement = Arrangement.spacedBy(2.dp),
        verticalAlignment = Alignment.Bottom
    ) {
        buckets.forEach { bucket ->
            val fraction = if (largest == 0) 0f else bucket.count / largest.toFloat()
            Column(
                modifier = Modifier.weight(1f),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Text(
                    text = if (bucket.count > 0) bucket.count.toString() else "",
                    style = MaterialTheme.typography.labelSmall,
                    maxLines = 1
                )
                Box(
                    modifier = Modifier
                        .fillMaxWidth(0.7f)
                        .height(maxOf(barAreaHeight * fraction, 2.dp))
                        .background(
                            color = if (bucket.count > 0) barColor else emptyColor,
                            shape = RoundedCornerShape(topStart = 4.dp, topEnd = 4.dp)
                        )
                )
                Text(
                    text = bucket.label,
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Clip
                )
            }
        }
    }
}
EOF

w $B/features/analytics/AnalyticsViewModel.kt <<'EOF'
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
EOF

w $B/features/analytics/AnalyticsScreen.kt <<'EOF'
@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.analytics

import android.text.format.DateUtils
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.analytics.AnalyticsCalculator
import `in`.hariom.callguard.domain.analytics.ChartGranularity
import `in`.hariom.callguard.domain.model.DateRange
import `in`.hariom.callguard.ui.components.BarChart
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import `in`.hariom.callguard.ui.components.StatCard
import `in`.hariom.callguard.ui.components.displayText

private val DateRange.label: String
    get() = when (this) {
        DateRange.ALL -> "All time"
        DateRange.TODAY -> "Today"
        DateRange.LAST_7_DAYS -> "7 days"
        DateRange.LAST_30_DAYS -> "30 days"
    }

private val ChartGranularity.label: String
    get() = when (this) {
        ChartGranularity.DAILY -> "Daily"
        ChartGranularity.WEEKLY -> "Weekly"
        ChartGranularity.MONTHLY -> "Monthly"
    }

private val ChartGranularity.caption: String
    get() = when (this) {
        ChartGranularity.DAILY -> "Last ${AnalyticsCalculator.DAILY_DAYS} days"
        ChartGranularity.WEEKLY -> "Last ${AnalyticsCalculator.WEEKLY_WEEKS} weeks (weeks start on Monday)"
        ChartGranularity.MONTHLY -> "Last ${AnalyticsCalculator.MONTHLY_MONTHS} months"
    }

@Composable
fun AnalyticsScreen(viewModel: AnalyticsViewModel = hiltViewModel()) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    val context = LocalContext.current

    if (!state.loaded) return

    if (state.total == 0) {
        FeatureEmptyScreen(
            title = "Analytics",
            icon = Icons.Filled.BarChart,
            emptyTitle = "No data to show",
            emptyDescription = "Statistics are calculated from calls blocked on this device. " +
                "Nothing has been blocked yet."
        )
        return
    }

    ScreenScaffold(title = "Analytics") { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        StatCard(state.today.toString(), "Today", Modifier.weight(1f))
                        StatCard(state.last7Days.toString(), "Last 7 days", Modifier.weight(1f))
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        StatCard(state.last30Days.toString(), "Last 30 days", Modifier.weight(1f))
                        StatCard(state.total.toString(), "All time", Modifier.weight(1f))
                    }
                }
            }

            item { SectionHeader("Trend") }
            item {
                PremiumCard(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Row(
                            modifier = Modifier.horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            ChartGranularity.entries.forEach { option ->
                                FilterChip(
                                    selected = state.granularity == option,
                                    onClick = { viewModel.setGranularity(option) },
                                    label = { Text(option.label) }
                                )
                            }
                        }
                        val chartTotal = state.chart.sumOf { it.count }
                        val busiest = state.chart.maxByOrNull { it.count }
                        BarChart(
                            buckets = state.chart,
                            description = "Bar chart. ${state.granularity.caption}. " +
                                "$chartTotal blocked calls in total." +
                                if (busiest != null && busiest.count > 0) {
                                    " Most in the period starting ${busiest.label}: ${busiest.count}."
                                } else {
                                    ""
                                }
                        )
                        Text(
                            text = "${state.granularity.caption}: $chartTotal blocked",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }

            item { SectionHeader("Details") }
            item {
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    DateRange.entries.forEach { option ->
                        FilterChip(
                            selected = state.range == option,
                            onClick = { viewModel.setRange(option) },
                            label = { Text(option.label) }
                        )
                    }
                }
            }

            if (state.rangeTotal == 0) {
                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        Text(
                            text = "No blocked calls in this period.",
                            style = MaterialTheme.typography.bodyMedium,
                            modifier = Modifier.padding(16.dp)
                        )
                    }
                }
            } else {
                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        Column(
                            modifier = Modifier.padding(16.dp),
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Text("Why calls were blocked", style = MaterialTheme.typography.titleMedium)
                            state.reasons.forEach { item ->
                                val percent = AnalyticsCalculator.percent(item.count, state.rangeTotal)
                                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Row {
                                        Text(
                                            text = item.reason.displayText,
                                            style = MaterialTheme.typography.bodyMedium,
                                            modifier = Modifier.weight(1f)
                                        )
                                        Text(
                                            text = "${item.count} ($percent%)",
                                            style = MaterialTheme.typography.bodyMedium
                                        )
                                    }
                                    LinearProgressIndicator(
                                        progress = { item.count / state.rangeTotal.toFloat() },
                                        modifier = Modifier.fillMaxWidth()
                                    )
                                }
                            }
                            if (state.hiddenCount > 0) {
                                Text(
                                    text = "Hidden numbers blocked: ${state.hiddenCount}",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                        }
                    }
                }

                item {
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        StatCard(
                            value = state.strictCount.toString(),
                            label = "Strict mode · ${AnalyticsCalculator.percent(state.strictCount, state.rangeTotal)}%",
                            modifier = Modifier.weight(1f)
                        )
                        StatCard(
                            value = state.smartCount.toString(),
                            label = "Smart mode · ${AnalyticsCalculator.percent(state.smartCount, state.rangeTotal)}%",
                            modifier = Modifier.weight(1f)
                        )
                    }
                }

                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        Column(
                            modifier = Modifier.padding(16.dp),
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Text("Most blocked numbers", style = MaterialTheme.typography.titleMedium)
                            if (state.topNumbers.isEmpty()) {
                                Text(
                                    text = "Only hidden numbers were blocked in this period.",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                            state.topNumbers.forEach { top ->
                                val last = DateUtils.formatDateTime(
                                    context,
                                    top.lastMillis,
                                    DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_TIME or
                                        DateUtils.FORMAT_ABBREV_MONTH
                                )
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(
                                            text = top.contactName ?: top.number,
                                            style = MaterialTheme.typography.titleMedium
                                        )
                                        Text(
                                            text = (if (top.contactName != null) "${top.number} · " else "") +
                                                "last $last",
                                            style = MaterialTheme.typography.bodyMedium,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                    Text("${top.count}×", style = MaterialTheme.typography.titleMedium)
                                }
                            }
                        }
                    }
                }
            }

            item {
                Text(
                    text = "These numbers come only from calls HCC CALLGUARD blocked on this " +
                        "device. Allowed calls and WhatsApp notifications are not counted.",
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}
EOF

# ================================================================ TESTS
w $T/domain/analytics/AnalyticsCalculatorTest.kt <<'EOF'
package `in`.hariom.callguard.domain.analytics

import java.time.ZoneId
import java.time.ZonedDateTime
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AnalyticsCalculatorTest {

    private val utc = ZoneId.of("UTC")
    private val india = ZoneId.of("Asia/Kolkata")

    /** January 2026: the 5th is a Monday. */
    private fun at(zone: ZoneId, day: Int, hour: Int = 12, minute: Int = 0, month: Int = 1): Long =
        ZonedDateTime.of(2026, month, day, hour, minute, 0, 0, zone).toInstant().toEpochMilli()

    private fun List<ChartBucket>.counts() = map { it.count }

    @Test
    fun percent_roundsAndNeverDividesByZero() {
        assertEquals(0, AnalyticsCalculator.percent(0, 0))
        assertEquals(33, AnalyticsCalculator.percent(1, 3))
        assertEquals(67, AnalyticsCalculator.percent(2, 3))
        assertEquals(100, AnalyticsCalculator.percent(5, 5))
    }

    @Test
    fun noCalls_givesEveryBarAsARealZero() {
        val buckets = AnalyticsCalculator.buckets(emptyList(), ChartGranularity.DAILY, at(utc, 18), utc)
        assertEquals(AnalyticsCalculator.DAILY_DAYS, buckets.size)
        assertTrue(buckets.all { it.count == 0 })
    }

    @Test
    fun daily_endsToday_andCountsEachDay() {
        val now = at(utc, 18)
        val calls = listOf(at(utc, 18, 1), at(utc, 18, 23), at(utc, 17), at(utc, 5))
        val buckets = AnalyticsCalculator.dailyBuckets(calls, 14, now, utc)
        assertEquals(14, buckets.size)
        assertEquals(2, buckets.last().count)
        assertEquals(1, buckets[buckets.size - 2].count)
        assertEquals("18", buckets.last().label)
        assertEquals(4, buckets.sumOf { it.count })
    }

    @Test
    fun daily_ignoresCallsOlderThanTheRange()  {
        val now = at(utc, 18)
        val buckets = AnalyticsCalculator.dailyBuckets(listOf(at(utc, 4)), 14, now, utc)
        assertEquals(0, buckets.sumOf { it.count })
    }

    @Test
    fun daily_usesTheLocalDay_notUtc() {
        // 18:45 UTC on the 5th is 00:15 on the 6th in India (UTC+5:30).
        val timestamp = at(utc, 5, 18, 45)
        val now = at(india, 6, 12)
        val buckets = AnalyticsCalculator.dailyBuckets(listOf(timestamp), 14, now, india)
        assertEquals("6", buckets.last().label)
        assertEquals(1, buckets.last().count)
        assertEquals(0, buckets[buckets.size - 2].count)
    }

    @Test
    fun daily_midnightBelongsToTheNewDay() {
        val now = at(utc, 18)
        val buckets = AnalyticsCalculator.dailyBuckets(listOf(at(utc, 18, 0, 0)), 14, now, utc)
        assertEquals(1, buckets.last().count)
    }

    private fun on(year: Int, month: Int, day: Int, hour: Int = 12, minute: Int = 0): Long =
        ZonedDateTime.of(year, month, day, hour, minute, 0, 0, utc).toInstant().toEpochMilli()

    private fun on(year: Int, month: Int, day: Int, zone: ZoneId = utc): Long =
        ZonedDateTime.of(year, month, day, 12, 0, 0, 0, zone).toInstant().toEpochMilli()

    @Test
    fun weekly_startsOnMonday_andCoversEightWeeks() {
        // Sunday 18 January 2026. Its week began on Monday the 12th; the first of the eight
        // weeks began on Monday 24 November 2025.
        val now = on(2026, 1, 18)
        val calls = listOf(
            on(2026, 1, 12), on(2026, 1, 18),   // this week
            on(2026, 1, 11), on(2026, 1, 5),    // the week before
            on(2025, 12, 29),                   // two weeks before
            on(2025, 11, 23)                    // the Sunday before the first week: not counted
        )
        val buckets = AnalyticsCalculator.buckets(calls, ChartGranularity.WEEKLY, now, utc)
        assertEquals(AnalyticsCalculator.WEEKLY_WEEKS, buckets.size)
        assertEquals(listOf(0, 0, 0, 0, 0, 1, 2, 2), buckets.counts())
        assertEquals(ZonedDateTime.of(2026, 1, 12, 0, 0, 0, 0, utc).toInstant().toEpochMilli(), buckets.last().startMillis)
        assertEquals(ZonedDateTime.of(2025, 11, 24, 0, 0, 0, 0, utc).toInstant().toEpochMilli(), buckets.first().startMillis)
    }

    @Test
    fun monthly_coversSixMonths_andSplitsOnMonthBoundaries() {
        // Six months ending January 2026 start on 1 August 2025.
        val now = on(2026, 1, 18)
        val calls = listOf(
            on(2026, 1, 2),
            on(2025, 12, 31), on(2025, 12, 1),
            on(2025, 8, 1),
            on(2025, 7, 31)                     // before the range: not counted
        )
        val buckets = AnalyticsCalculator.buckets(calls, ChartGranularity.MONTHLY, now, utc)
        assertEquals(AnalyticsCalculator.MONTHLY_MONTHS, buckets.size)
        assertEquals(listOf(1, 0, 0, 0, 2, 1), buckets.counts())
        assertEquals(ZonedDateTime.of(2026, 1, 1, 0, 0, 0, 0, utc).toInstant().toEpochMilli(), buckets.last().startMillis)
    }

    @Test
    fun chartStart_isTheFirstBarsStart() {
        val now = at(utc, 18)
        ChartGranularity.entries.forEach { granularity ->
            val buckets = AnalyticsCalculator.buckets(emptyList(), granularity, now, utc)
            assertEquals(buckets.first().startMillis, AnalyticsCalculator.chartStartMillis(granularity, now, utc))
        }
    }

    @Test
    fun dailyStart_matchesTheFirstOfTheRequestedDays() {
        val now = at(utc, 18)
        assertEquals(at(utc, 12, 0), AnalyticsCalculator.dailyStartMillis(7, now, utc))
    }
}
EOF

echo
echo "Phase 8 files created. Next: commit, push and watch the build."
