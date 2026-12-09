package `in`.hariom.callguard.features.whitelist

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.runtime.Composable
import androidx.hilt.navigation.compose.hiltViewModel
import `in`.hariom.callguard.features.lists.NumberListScreen
import `in`.hariom.callguard.features.lists.WhitelistViewModel

@Composable
fun WhitelistScreen(
    onBack: () -> Unit,
    viewModel: WhitelistViewModel = hiltViewModel()
) {
    NumberListScreen(
        title = "Whitelist",
        icon = Icons.Filled.CheckCircle,
        emptyTitle = "No trusted numbers",
        emptyDescription = "Numbers you add here are allowed to ring. Mark a number as an " +
            "emergency number to allow it even if it is also blacklisted.",
        showEmergencyOption = true,
        viewModel = viewModel,
        onBack = onBack
    )
}
