package `in`.hariom.callguard.features.backup

import android.content.Context
import android.text.format.DateUtils
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.backup.RestoreMode
import `in`.hariom.callguard.domain.backup.SectionPlan
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import java.time.LocalDate
import kotlinx.coroutines.launch

private fun toast(context: Context, text: String) =
    Toast.makeText(context, text, Toast.LENGTH_LONG).show()

@Composable
fun BackupRestoreScreen(
    onBack: () -> Unit,
    viewModel: BackupViewModel = hiltViewModel()
) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var confirming by remember { mutableStateOf(false) }
    val preview = state.preview

    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                toast(context, if (viewModel.exportBackup(uri)) "Backup saved" else "The backup could not be saved")
            }
        }
    }
    val historyLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/csv")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                toast(context, if (viewModel.exportHistory(uri)) "History exported" else "The export failed")
            }
        }
    }
    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            scope.launch { viewModel.loadBackup(uri)?.let { toast(context, it) } }
        }
    }

    ScreenScaffold(
        title = "Backup & Restore",
        onBack = { if (preview != null) viewModel.dismissPreview() else onBack() }
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            if (state.busy) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    CircularProgressIndicator(modifier = Modifier.size(24.dp))
                    Text("Working...")
                }
            }

            if (preview == null) {
                SectionHeader("Back up")
                PremiumCard(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Text(
                            text = "Saves your whitelist, blacklist, firewall rules, schedules, " +
                                "profiles, protection mode and Smart rules to a file you choose. " +
                                "Blocked call history is not included; export it as CSV instead.",
                            style = MaterialTheme.typography.bodyMedium
                        )
                        Text(
                            text = "The file is plain text and not encrypted. It contains your " +
                                "phone numbers and names, so keep it somewhere private.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Button(
                            onClick = { exportLauncher.launch("hcc-callguard-backup-${LocalDate.now()}.json") },
                            enabled = !state.busy,
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Export backup (JSON)") }
                        OutlinedButton(
                            onClick = { historyLauncher.launch("hcc-callguard-blocked-calls-${LocalDate.now()}.csv") },
                            enabled = !state.busy,
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Export blocked call history (CSV)") }
                    }
                }

                SectionHeader("Restore")
                PremiumCard(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Text(
                            text = "Choose a backup file made by HCC CALLGUARD. You will see what " +
                                "it contains and what would change before anything is restored.",
                            style = MaterialTheme.typography.bodyMedium
                        )
                        Button(
                            onClick = { importLauncher.launch(arrayOf("*/*")) },
                            enabled = !state.busy,
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Choose a backup file") }
                    }
                }
            } else {
                PreviewContent(
                    preview = preview,
                    busy = state.busy,
                    onMode = viewModel::setMode,
                    onRestoreSettings = viewModel::setRestoreSettings,
                    onCancel = viewModel::dismissPreview,
                    onRestore = { confirming = true }
                )
            }
        }
    }

    if (confirming && preview != null) {
        val replace = preview.mode == RestoreMode.REPLACE
        AlertDialog(
            onDismissRequest = { confirming = false },
            title = { Text(if (replace) "Replace your data?" else "Restore this backup?") },
            text = {
                Text(
                    if (replace) {
                        "${preview.plan.totalRemoved} of your current entries are deleted first, " +
                            "then ${preview.plan.totalToAdd} are restored from the file. " +
                            "This cannot be undone."
                    } else {
                        "${preview.plan.totalToAdd} new entries are added. Your current entries " +
                            "are kept and ${preview.plan.totalDuplicates} duplicates are skipped."
                    }
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        confirming = false
                        scope.launch {
                            val result = viewModel.restore()
                            if (result != null) {
                                toast(
                                    context,
                                    "Restored: ${result.added} added, ${result.skippedDuplicates} " +
                                        "duplicates skipped" +
                                        if (result.removed > 0) ", ${result.removed} removed" else ""
                                )
                            }
                        }
                    }
                ) { Text(if (replace) "Replace" else "Restore") }
            },
            dismissButton = { TextButton(onClick = { confirming = false }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun PreviewContent(
    preview: RestorePreview,
    busy: Boolean,
    onMode: (RestoreMode) -> Unit,
    onRestoreSettings: (Boolean) -> Unit,
    onCancel: () -> Unit,
    onRestore: () -> Unit
) {
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val plan = preview.plan
    val replace = preview.mode == RestoreMode.REPLACE

    SectionHeader("Restore preview")
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            val meta = preview.meta
            if (meta != null && meta.createdAtMillis > 0) {
                val created = DateUtils.formatDateTime(
                    context,
                    meta.createdAtMillis,
                    DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_ABBREV_MONTH
                )
                Text(
                    text = "Backup made on $created" +
                        if (meta.appVersion.isNotBlank()) " by version ${meta.appVersion}" else "",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            SectionLine("Whitelist", plan.whitelist, replace)
            SectionLine("Blacklist", plan.blacklist, replace)
            SectionLine("Firewall rules", plan.firewallRules, replace)
            SectionLine("Schedules", plan.schedules, replace)
            SectionLine("Profiles", plan.profiles, replace)
        }
    }

    if (preview.problems.isNotEmpty()) {
        PremiumCard(modifier = Modifier.fillMaxWidth()) {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text(
                    text = "${preview.problems.size} entries are invalid and will be skipped",
                    style = MaterialTheme.typography.titleMedium
                )
                preview.problems.take(MAX_SHOWN_PROBLEMS).forEach {
                    Text(it, style = MaterialTheme.typography.bodyMedium)
                }
                if (preview.problems.size > MAX_SHOWN_PROBLEMS) {
                    Text(
                        text = "and ${preview.problems.size - MAX_SHOWN_PROBLEMS} more",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                OutlinedButton(
                    onClick = {
                        clipboard.setText(AnnotatedString(preview.problems.joinToString("\n")))
                        toast(context, "Error report copied")
                    }
                ) { Text("Copy error report") }
            }
        }
    }

    SectionHeader("How to restore")
    ModeOption(
        title = "Merge",
        description = "Adds what is new and keeps everything you have. Duplicates are skipped.",
        selected = !replace,
        onSelect = { onMode(RestoreMode.MERGE) }
    )
    ModeOption(
        title = "Replace everything",
        description = "Deletes your current whitelist, blacklist, firewall rules, schedules and " +
            "profiles first, then restores the file.",
        selected = replace,
        onSelect = { onMode(RestoreMode.REPLACE) }
    )

    if (!preview.incoming.settings.isEmpty) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .toggleable(
                    value = preview.restoreSettings,
                    role = Role.Checkbox,
                    onValueChange = onRestoreSettings
                ),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Checkbox(checked = preview.restoreSettings, onCheckedChange = null)
            Text(
                text = "Also restore the protection mode and Smart rules from the file. " +
                    "This changes your current settings.",
                style = MaterialTheme.typography.bodyMedium
            )
        }
    }

    val nothingToDo = plan.totalToAdd == 0 && !preview.restoreSettings && !(replace && plan.totalRemoved > 0)
    if (nothingToDo) {
        Text(
            text = "There is nothing new to restore from this file.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }

    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
        OutlinedButton(onClick = onCancel, modifier = Modifier.weight(1f)) { Text("Cancel") }
        Button(
            onClick = onRestore,
            enabled = !busy && !nothingToDo,
            modifier = Modifier.weight(1f)
        ) { Text(if (replace) "Replace..." else "Restore...") }
    }
}

private const val MAX_SHOWN_PROBLEMS = 20

@Composable
private fun SectionLine(name: String, plan: SectionPlan<*>, replace: Boolean) {
    val parts = buildList {
        add("${plan.toAdd.size} new")
        add("${plan.duplicates} duplicates skipped")
        if (replace && plan.removed > 0) add("${plan.removed} current deleted")
    }
    Column {
        Text(name, style = MaterialTheme.typography.titleMedium)
        Text(
            text = parts.joinToString(", "),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}

@Composable
private fun ModeOption(title: String, description: String, selected: Boolean, onSelect: () -> Unit) {
    PremiumCard(
        modifier = Modifier
            .fillMaxWidth()
            .selectable(selected = selected, role = Role.RadioButton, onClick = onSelect),
        borderColor = if (selected) {
            MaterialTheme.colorScheme.primary
        } else {
            MaterialTheme.colorScheme.outline.copy(alpha = 0.25f)
        }
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(title, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = description,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            RadioButton(selected = selected, onClick = null)
        }
    }
}
