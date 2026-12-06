package `in`.hariom.callguard.features.firewall

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Security
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun FirewallScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Firewall",
        icon = Icons.Filled.Security,
        emptyTitle = "No firewall rules",
        emptyDescription = "Advanced rules, such as number prefixes, will be created here. " +
            "Firewall rules are not available in this version yet.",
        onBack = onBack
    )
}
