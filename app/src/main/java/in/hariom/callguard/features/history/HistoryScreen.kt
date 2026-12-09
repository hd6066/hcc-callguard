package `in`.hariom.callguard.features.history

import android.widget.Toast
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.History
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.ui.components.BlockedCallRow
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import kotlinx.coroutines.launch

@Composable
fun HistoryScreen(viewModel: HistoryViewModel = hiltViewModel()) {
    val calls by viewModel.calls.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    fun report(result: SaveResult, listName: String) {
        val message = when (result) {
            is SaveResult.Saved -> "Added to the $listName"
            is SaveResult.Duplicate -> "Already on the $listName"
            else -> "This number cannot be added"
        }
        Toast.makeText(context, message, Toast.LENGTH_SHORT).show()
    }

    if (calls.isEmpty()) {
        FeatureEmptyScreen(
            title = "Blocked History",
            icon = Icons.Filled.History,
            emptyTitle = "No blocked calls yet",
            emptyDescription = "Calls blocked by HCC CALLGUARD will be listed here with the " +
                "date and reason. History is kept only on this device."
        )
    } else {
        ScreenScaffold(title = "Blocked History") { padding ->
            LazyColumn(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(padding),
                contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                items(calls, key = { it.id }) { call ->
                    PremiumCard {
                        BlockedCallRow(call = call)
                        val number = call.number
                        if (number != null) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 8.dp),
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                TextButton(
                                    onClick = {
                                        scope.launch {
                                            report(viewModel.addToWhitelist(number), "whitelist")
                                        }
                                    }
                                ) { Text("Add to whitelist") }
                                TextButton(
                                    onClick = {
                                        scope.launch {
                                            report(viewModel.addToBlacklist(number), "blacklist")
                                        }
                                    }
                                ) { Text("Add to blacklist") }
                            }
                        }
                    }
                }
            }
        }
    }
}
