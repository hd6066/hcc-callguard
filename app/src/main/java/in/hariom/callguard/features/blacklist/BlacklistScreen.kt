package `in`.hariom.callguard.features.blacklist

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Block
import androidx.compose.runtime.Composable
import androidx.hilt.navigation.compose.hiltViewModel
import `in`.hariom.callguard.features.lists.BlacklistViewModel
import `in`.hariom.callguard.features.lists.NumberListScreen

@Composable
fun BlacklistScreen(
    onBack: () -> Unit,
    viewModel: BlacklistViewModel = hiltViewModel()
) {
    NumberListScreen(
        title = "Blacklist",
        icon = Icons.Filled.Block,
        emptyTitle = "No blocked numbers",
        emptyDescription = "Numbers you add here are rejected, even if they are saved in " +
            "your contacts. Emergency whitelist numbers are still allowed.",
        showEmergencyOption = false,
        viewModel = viewModel,
        onBack = onBack
    )
}
