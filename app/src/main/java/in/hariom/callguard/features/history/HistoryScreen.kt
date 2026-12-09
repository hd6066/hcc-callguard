@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.history

import android.content.Context
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DateRange
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.ui.components.BlockedCallRow
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import java.time.LocalDate
import kotlinx.coroutines.launch

private val DateRange.label: String
    get() = when (this) {
        DateRange.ALL -> "All time"
        DateRange.TODAY -> "Today"
        DateRange.LAST_7_DAYS -> "7 days"
        DateRange.LAST_30_DAYS -> "30 days"
    }

/** The reasons that can actually appear in the history, with short names for the chips. */
private val FILTER_REASONS: List<Pair<DecisionReason, String>> = listOf(
    DecisionReason.BLACKLISTED to "Blacklist",
    DecisionReason.UNSAVED_STRICT to "Strict mode",
    DecisionReason.UNKNOWN_CALLER_SMART to "Unknown caller",
    DecisionReason.FIREWALL_RULE to "Firewall",
    DecisionReason.FIREWALL_HIDDEN to "Hidden ID"
)

private fun toast(context: Context, text: String) =
    Toast.makeText(context, text, Toast.LENGTH_SHORT).show()

@Composable
fun HistoryScreen(viewModel: HistoryViewModel = hiltViewModel()) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var query by rememberSaveable { mutableStateOf("") }
    var deleting by remember { mutableStateOf<BlockedCall?>(null) }
    var unblocking by remember { mutableStateOf<BlockedCall?>(null) }
    var clearing by remember { mutableStateOf(false) }

    LaunchedEffect(query) { viewModel.setQuery(query) }

    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/csv")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                toast(context, if (viewModel.export(uri)) "History exported" else "Export failed")
            }
        }
    }

    if (!state.loaded) return

    if (state.totalCount == 0) {
        FeatureEmptyScreen(
            title = "Blocked History",
            icon = Icons.Filled.History,
            emptyTitle = "No blocked calls yet",
            emptyDescription = "Calls blocked by HCC CALLGUARD will be listed here with the " +
                "date, reason and rule. History is kept only on this device."
        )
        return
    }

    ScreenScaffold(title = "Blocked History") { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                androidx.compose.foundation.layout.Column(
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    OutlinedTextField(
                        value = query,
                        onValueChange = { query = it },
                        label = { Text("Search number, name or rule") },
                        leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        DateRange.entries.forEach { range ->
                            FilterChip(
                                selected = state.filter.dateRange == range,
                                onClick = { viewModel.setDateRange(range) },
                                label = { Text(range.label) }
                            )
                        }
                    }
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        FILTER_REASONS.forEach { (reason, label) ->
                            FilterChip(
                                selected = reason in state.filter.reasons,
                                onClick = { viewModel.toggleReason(reason) },
                                label = { Text(label) }
                            )
                        }
                    }
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        FilterChip(
                            selected = true,
                            onClick = { viewModel.setNewestFirst(!state.filter.newestFirst) },
                            label = { Text(if (state.filter.newestFirst) "Newest first" else "Oldest first") }
                        )
                        state.filter.number?.let { number ->
                            FilterChip(
                                selected = true,
                                onClick = { viewModel.setNumber(null) },
                                label = { Text("Number: $number") },
                                trailingIcon = {
                                    Icon(Icons.Filled.Close, contentDescription = "Remove number filter")
                                }
                            )
                        }
                    }
                    Text(
                        text = "${state.matchingCount} of ${state.totalCount} blocked calls" +
                            if (state.matchingCount > state.calls.size) {
                                " (showing the ${if (state.filter.newestFirst) "newest" else "oldest"} ${state.calls.size})"
                            } else {
                                ""
                            },
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        TextButton(
                            onClick = {
                                exportLauncher.launch("hcc-callguard-blocked-calls-${LocalDate.now()}.csv")
                            },
                            enabled = state.matchingCount > 0
                        ) { Text("Export CSV") }
                        TextButton(onClick = { clearing = true }) { Text("Clear all history") }
                        if (state.filter.isActive) {
                            TextButton(
                                onClick = {
                                    query = ""
                                    viewModel.clearFilters()
                                }
                            ) { Text("Reset filters") }
                        }
                    }
                }
            }

            if (state.calls.isEmpty()) {
                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        EmptyState(
                            icon = Icons.Filled.Search,
                            title = "No calls match",
                            description = "Nothing in your history matches these filters."
                        )
                    }
                }
            } else {
                items(state.calls, key = { it.id }) { call ->
                    PremiumCard {
                        BlockedCallRow(
                            call = call,
                            trailing = {
                                CallMenu(
                                    call = call,
                                    onWhitelist = {
                                        val number = call.number ?: return@CallMenu
                                        scope.launch {
                                            toast(context, listMessage(viewModel.addToWhitelist(number), "whitelist"))
                                        }
                                    },
                                    onBlacklist = {
                                        val number = call.number ?: return@CallMenu
                                        scope.launch {
                                            toast(context, listMessage(viewModel.addToBlacklist(number), "blacklist"))
                                        }
                                    },
                                    onUnblock = { unblocking = call },
                                    onFilterNumber = { viewModel.setNumber(call.number) },
                                    onDelete = { deleting = call }
                                )
                            }
                        )
                    }
                }
            }
        }
    }

    deleting?.let { call ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Delete this record?") },
            text = { Text("Only this entry is removed from your history.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.delete(call.id)
                        deleting = null
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }

    unblocking?.let { call ->
        val number = call.number
        AlertDialog(
            onDismissRequest = { unblocking = null },
            title = { Text("Unblock ${number ?: "this caller"}?") },
            text = {
                Text(
                    "The number is removed from your blacklist and added to your whitelist, " +
                        "so its calls ring in Strict and Smart mode."
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        unblocking = null
                        if (number != null) {
                            scope.launch {
                                val result = viewModel.unblock(number)
                                toast(
                                    context,
                                    when {
                                        result.whitelist is SaveResult.Saved -> "Unblocked and added to the whitelist"
                                        result.whitelist is SaveResult.Duplicate -> "Unblocked: already on the whitelist"
                                        else -> "This number cannot be unblocked"
                                    }
                                )
                            }
                        }
                    }
                ) { Text("Unblock") }
            },
            dismissButton = { TextButton(onClick = { unblocking = null }) { Text("Cancel") } }
        )
    }

    if (clearing) {
        AlertDialog(
            onDismissRequest = { clearing = false },
            title = { Text("Clear all history?") },
            text = {
                Text("All ${state.totalCount} blocked call records are deleted from this device. This cannot be undone.")
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.clearAll()
                        clearing = false
                    }
                ) { Text("Clear all") }
            },
            dismissButton = { TextButton(onClick = { clearing = false }) { Text("Cancel") } }
        )
    }
}

private fun listMessage(result: SaveResult, listName: String): String = when (result) {
    is SaveResult.Saved -> "Added to the $listName"
    is SaveResult.Duplicate -> "Already on the $listName"
    else -> "This number cannot be added"
}

@Composable
private fun CallMenu(
    call: BlockedCall,
    onWhitelist: () -> Unit,
    onBlacklist: () -> Unit,
    onUnblock: () -> Unit,
    onFilterNumber: () -> Unit,
    onDelete: () -> Unit
) {
    var open by remember { mutableStateOf(false) }
    Box {
        IconButton(onClick = { open = true }) {
            Icon(Icons.Filled.MoreVert, contentDescription = "Actions for this record")
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            if (call.number != null) {
                DropdownMenuItem(
                    text = { Text("Add to whitelist") },
                    onClick = { open = false; onWhitelist() }
                )
                DropdownMenuItem(
                    text = { Text("Add to blacklist") },
                    onClick = { open = false; onBlacklist() }
                )
                DropdownMenuItem(
                    text = { Text("Unblock") },
                    onClick = { open = false; onUnblock() }
                )
                DropdownMenuItem(
                    text = { Text("Show only this number") },
                    onClick = { open = false; onFilterNumber() }
                )
            }
            DropdownMenuItem(
                text = { Text("Delete record") },
                onClick = { open = false; onDelete() }
            )
        }
    }
}
