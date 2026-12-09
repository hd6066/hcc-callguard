@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.lists

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.ContactsContract
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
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
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.ListSort
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import kotlinx.coroutines.launch

private val ListSort.label: String
    get() = when (this) {
        ListSort.NEWEST -> "Newest"
        ListSort.OLDEST -> "Oldest"
        ListSort.NAME -> "Name"
        ListSort.NUMBER -> "Number"
    }

@Composable
fun NumberListScreen(
    title: String,
    icon: ImageVector,
    emptyTitle: String,
    emptyDescription: String,
    showEmergencyOption: Boolean,
    viewModel: NumberListViewModel,
    onBack: () -> Unit
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    var query by rememberSaveable { mutableStateOf("") }
    var adding by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<NumberEntry?>(null) }
    var deleting by remember { mutableStateOf<NumberEntry?>(null) }

    LaunchedEffect(query) { viewModel.setQuery(query) }

    ScreenScaffold(title = title, onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            if (state.totalCount > 0) {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    label = { Text("Search name or number") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    ListSort.entries.forEach { option ->
                        FilterChip(
                            selected = state.sort == option,
                            onClick = { viewModel.setSort(option) },
                            label = { Text(option.label) }
                        )
                    }
                }
            }

            Box(modifier = Modifier.weight(1f)) {
                when {
                    state.totalCount == 0 -> Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState()),
                        verticalArrangement = Arrangement.Center
                    ) {
                        EmptyState(icon = icon, title = emptyTitle, description = emptyDescription)
                    }

                    state.entries.isEmpty() -> Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState()),
                        verticalArrangement = Arrangement.Center
                    ) {
                        EmptyState(
                            icon = Icons.Filled.Search,
                            title = "No matches",
                            description = "Nothing in this list matches your search."
                        )
                    }

                    else -> LazyColumn(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        items(state.entries, key = { it.id }) { entry ->
                            EntryCard(
                                entry = entry,
                                onEdit = { editing = entry },
                                onDelete = { deleting = entry }
                            )
                        }
                    }
                }
            }

            Button(
                onClick = { adding = true },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 12.dp)
            ) { Text("Add number") }
        }
    }

    if (adding) {
        EntryDialog(
            initial = null,
            showEmergencyOption = showEmergencyOption,
            onSave = { number, label, emergency ->
                viewModel.save(null, number, label, emergency)
            },
            onDismiss = { adding = false }
        )
    }

    editing?.let { entry ->
        EntryDialog(
            initial = entry,
            showEmergencyOption = showEmergencyOption,
            onSave = { number, label, emergency ->
                viewModel.save(entry.id, number, label, emergency)
            },
            onDismiss = { editing = null }
        )
    }

    deleting?.let { entry ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Remove this number?") },
            text = { Text("${entry.title} will be removed from this list.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.delete(entry.id)
                        deleting = null
                    }
                ) { Text("Remove") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun EntryCard(entry: NumberEntry, onEdit: () -> Unit, onDelete: () -> Unit) {
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier.padding(start = 16.dp, top = 8.dp, bottom = 8.dp, end = 4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = entry.title, style = MaterialTheme.typography.titleMedium)
                if (entry.label.isNotBlank()) {
                    Text(
                        text = entry.number,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                if (entry.isEmergency) {
                    Text(
                        text = "Emergency: always allowed",
                        style = MaterialTheme.typography.labelLarge,
                        color = MaterialTheme.colorScheme.primary
                    )
                }
            }
            IconButton(onClick = onEdit) {
                Icon(Icons.Filled.Edit, contentDescription = "Edit ${entry.title}")
            }
            IconButton(onClick = onDelete) {
                Icon(Icons.Filled.Delete, contentDescription = "Remove ${entry.title}")
            }
        }
    }
}

@Composable
private fun EntryDialog(
    initial: NumberEntry?,
    showEmergencyOption: Boolean,
    onSave: suspend (number: String, label: String, emergency: Boolean) -> SaveResult,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var number by remember { mutableStateOf(initial?.number.orEmpty()) }
    var label by remember { mutableStateOf(initial?.label.orEmpty()) }
    var emergency by remember { mutableStateOf(initial?.isEmergency ?: false) }
    var error by remember { mutableStateOf<String?>(null) }

    val picker = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        val uri = result.data?.data
        if (result.resultCode == Activity.RESULT_OK && uri != null) {
            readPickedContact(context, uri)?.let { picked ->
                number = picked.number.orEmpty()
                if (label.isBlank()) label = picked.name.orEmpty()
                error = null
            }
        }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "Add number" else "Edit number") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                OutlinedTextField(
                    value = number,
                    onValueChange = {
                        number = it
                        error = null
                    },
                    label = { Text("Phone number") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    isError = error != null,
                    supportingText = error?.let { message -> { Text(message) } },
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = label,
                    onValueChange = { label = it },
                    label = { Text("Name (optional)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedButton(
                    onClick = {
                        try {
                            picker.launch(
                                Intent(
                                    Intent.ACTION_PICK,
                                    ContactsContract.CommonDataKinds.Phone.CONTENT_URI
                                )
                            )
                        } catch (notFound: ActivityNotFoundException) {
                            error = "No contacts app was found."
                        }
                    }
                ) { Text("Choose from contacts") }
                if (showEmergencyOption) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Checkbox(checked = emergency, onCheckedChange = { emergency = it })
                        Text(
                            text = "Emergency number: always allowed, even if it is also blacklisted",
                            style = MaterialTheme.typography.bodyMedium
                        )
                    }
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        when (val result = onSave(number, label, emergency)) {
                            is SaveResult.Saved -> onDismiss()
                            is SaveResult.Duplicate ->
                                error = "Already in this list as ${result.existing.title}."
                            SaveResult.InvalidNumber -> error = "Enter a valid phone number."
                            SaveResult.NotFound -> onDismiss()
                        }
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}
