package `in`.hariom.callguard.features.analytics

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.BarChart
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun AnalyticsScreen() {
    FeatureEmptyScreen(
        title = "Analytics",
        icon = Icons.Filled.BarChart,
        emptyTitle = "No data to show",
        emptyDescription = "Statistics are calculated from blocked calls recorded on this device. " +
            "Nothing has been recorded yet."
    )
}
