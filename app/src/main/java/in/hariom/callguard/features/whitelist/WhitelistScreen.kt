package `in`.hariom.callguard.features.whitelist

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun WhitelistScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Whitelist",
        icon = Icons.Filled.CheckCircle,
        emptyTitle = "No trusted numbers",
        emptyDescription = "Numbers you trust will always be allowed. " +
            "Whitelist management is not available in this version yet.",
        onBack = onBack
    )
}
