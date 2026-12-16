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
