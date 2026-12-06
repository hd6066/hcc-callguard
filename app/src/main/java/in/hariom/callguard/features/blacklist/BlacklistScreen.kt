package `in`.hariom.callguard.features.blacklist

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Block
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun BlacklistScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Blacklist",
        icon = Icons.Filled.Block,
        emptyTitle = "No blocked numbers",
        emptyDescription = "Numbers you block manually will be listed here. " +
            "Blacklist management is not available in this version yet.",
        onBack = onBack
    )
}
