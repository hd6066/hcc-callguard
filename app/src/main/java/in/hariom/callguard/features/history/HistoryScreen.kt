package `in`.hariom.callguard.features.history

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.History
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun HistoryScreen() {
    FeatureEmptyScreen(
        title = "Blocked History",
        icon = Icons.Filled.History,
        emptyTitle = "No blocked calls yet",
        emptyDescription = "Calls blocked by HCC CALLGUARD will be listed here with the date, " +
            "reason and rule. History is kept only on this device."
    )
}
