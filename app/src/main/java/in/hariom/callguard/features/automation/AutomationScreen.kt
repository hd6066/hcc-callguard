package `in`.hariom.callguard.features.automation

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Schedule
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun AutomationScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Automation",
        icon = Icons.Filled.Schedule,
        emptyTitle = "No schedules",
        emptyDescription = "Protection schedules and temporary protection will be set up here. " +
            "Automation is not available in this version yet.",
        onBack = onBack
    )
}
