@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.firewall

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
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
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Security
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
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
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.firewall.FirewallDescriber
import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.ContactsPermissionStatus
import `in`.hariom.callguard.features.setup.SetupViewModel
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.theme.StatusAmber
import kotlinx.coroutines.launch

private val FirewallRuleType.label: String
    get() = when (this) {
        FirewallRuleType.PREFIX -> "Prefix"
        FirewallRuleType.COUNTRY_CODE -> "Country code"
        FirewallRuleType.INTERNATIONAL -> "International"
        FirewallRuleType.PATTERN -> "Pattern"
        FirewallRuleType.REPEATED_CALLER -> "Repeated caller"
        FirewallRuleType.HIDDEN_PRIVATE -> "Private ID"
        FirewallRuleType.HIDDEN_UNAVAILABLE -> "Unavailable ID"
    }

private fun FirewallRuleType.needsContacts(): Boolean =
    this != FirewallRuleType.HIDDEN_PRIVATE && this != FirewallRuleType.HIDDEN_UNAVAILABLE

@Composable
fun FirewallScreen(
    onBack: () -> Unit,
    viewModel: FirewallViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel()
) {
    val rules by viewModel.rules.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()
    OnActivityResume { setupViewModel.refresh(false) }

    var adding by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<FirewallRule?>(null) }
    var deleting by remember { mutableStateOf<FirewallRule?>(null) }

    val contactsMissing = readiness.contacts != ContactsPermissionStatus.GRANTED &&
        rules.any { it.enabled && it.type.needsContacts() }

    ScreenScaffold(title = "Firewall", onBack = onBack) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Text(
                    text = "Firewall rules apply in Smart mode, after your emergency numbers, " +
                        "blacklist and whitelist are checked. A rule never blocks a number " +
                        "saved in your contacts. Strict mode only uses the caller ID rules, " +
                        "because it already blocks every unsaved number. A country code comes " +
                        "from the number's prefix and does not prove where a caller really is.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }

            if (contactsMissing) {
                item {
                    PremiumCard(
                        modifier = Modifier.fillMaxWidth(),
                        containerColor = StatusAmber.copy(alpha = 0.15f),
                        borderColor = StatusAmber.copy(alpha = 0.6f)
                    ) {
                        Text(
                            text = "Contacts access is off. Number rules cannot run until you " +
                                "allow it, because saved contacts must never be blocked. " +
                                "Calls are allowed in the meantime.",
                            style = MaterialTheme.typography.bodyMedium,
                            modifier = Modifier.padding(16.dp)
                        )
                    }
                }
            }

            item { NumberTester(onTest = viewModel::testNumber) }

            if (rules.isEmpty()) {
                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        EmptyState(
                            icon = Icons.Filled.Security,
                            title = "No firewall rules",
                            description = "Add a rule to block number prefixes, country codes, " +
                                "international calls, repeated callers or hidden caller IDs."
                        )
                    }
                }
            } else {
                items(rules, key = { it.id }) { rule ->
                    val index = rules.indexOf(rule)
                    RuleCard(
                        rule = rule,
                        canMoveUp = index > 0,
                        canMoveDown = index < rules.lastIndex,
                        onToggle = { viewModel.setEnabled(rule.id, it) },
                        onMoveUp = { viewModel.move(rule.id, up = true) },
                        onMoveDown = { viewModel.move(rule.id, up = false) },
                        onEdit = { editing = rule },
                        onDelete = { deleting = rule }
                    )
                }
            }

            item {
                Button(onClick = { adding = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Add rule")
                }
            }
        }
    }

    if (adding) {
        RuleDialog(
            initial = null,
            homeRegion = viewModel.homeRegion(),
            onSave = { draft -> viewModel.save(null, draft) },
            onPreview = { draft -> viewModel.previewContacts(draft) },
            onDismiss = { adding = false }
        )
    }

    editing?.let { rule ->
        RuleDialog(
            initial = rule,
            homeRegion = viewModel.homeRegion(),
            onSave = { draft -> viewModel.save(rule.id, draft) },
            onPreview = { draft -> viewModel.previewContacts(draft) },
            onDismiss = { editing = null }
        )
    }

    deleting?.let { rule ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Delete rule?") },
            text = { Text("\"${rule.name}\" will be deleted.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.delete(rule.id)
                        deleting = null
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun NumberTester(onTest: (String) -> String) {
    var number by remember { mutableStateOf("") }
    var result by remember { mutableStateOf<String?>(null) }

    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Test a number", style = MaterialTheme.typography.titleMedium)
            OutlinedTextField(
                value = number,
                onValueChange = {
                    number = it
                    result = null
                },
                label = { Text("Phone number") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                modifier = Modifier.fillMaxWidth()
            )
            OutlinedButton(onClick = { result = onTest(number) }) { Text("Check") }
            result?.let { Text(it, style = MaterialTheme.typography.bodyMedium) }
            Text(
                text = "Repeated caller and caller ID rules cannot be tested here.",
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
private fun RuleCard(
    rule: FirewallRule,
    canMoveUp: Boolean,
    canMoveDown: Boolean,
    onToggle: (Boolean) -> Unit,
    onMoveUp: () -> Unit,
    onMoveDown: () -> Unit,
    onEdit: () -> Unit,
    onDelete: () -> Unit
) {
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(start = 16.dp, top = 12.dp, end = 8.dp, bottom = 4.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(rule.name, style = MaterialTheme.typography.titleMedium)
                    Text(
                        text = FirewallDescriber.describe(rule),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Switch(
                    checked = rule.enabled,
                    onCheckedChange = onToggle,
                    modifier = Modifier.padding(end = 8.dp)
                )
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onMoveUp, enabled = canMoveUp) {
                    Icon(Icons.Filled.KeyboardArrowUp, contentDescription = "Move ${rule.name} up")
                }
                IconButton(onClick = onMoveDown, enabled = canMoveDown) {
                    Icon(Icons.Filled.KeyboardArrowDown, contentDescription = "Move ${rule.name} down")
                }
                IconButton(onClick = onEdit) {
                    Icon(Icons.Filled.Edit, contentDescription = "Edit ${rule.name}")
                }
                IconButton(onClick = onDelete) {
                    Icon(Icons.Filled.Delete, contentDescription = "Delete ${rule.name}")
                }
            }
        }
    }
}

@Composable
private fun RuleDialog(
    initial: FirewallRule?,
    homeRegion: String?,
    onSave: suspend (FirewallDraft) -> RuleSaveResult,
    onPreview: suspend (FirewallDraft) -> ContactImpact,
    onDismiss: () -> Unit
) {
    val scope = rememberCoroutineScope()
    var type by remember { mutableStateOf(initial?.type ?: FirewallRuleType.PREFIX) }
    var name by remember { mutableStateOf(initial?.name.orEmpty()) }
    var value by remember { mutableStateOf(initial?.value.orEmpty()) }
    var threshold by remember { mutableStateOf((initial?.threshold ?: 3).toString()) }
    var window by remember { mutableStateOf((initial?.windowMinutes ?: 10).toString()) }
    var error by remember { mutableStateOf<String?>(null) }
    var impact by remember { mutableStateOf<String?>(null) }

    fun draft() = FirewallDraft(
        name = name,
        type = type,
        value = value,
        threshold = threshold.toIntOrNull() ?: 0,
        windowMinutes = window.toIntOrNull() ?: 0
    )

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "Add rule" else "Edit rule") },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    FirewallRuleType.entries.forEach { option ->
                        FilterChip(
                            selected = type == option,
                            onClick = {
                                type = option
                                error = null
                                impact = null
                            },
                            label = { Text(option.label) }
                        )
                    }
                }

                when (type) {
                    FirewallRuleType.PREFIX -> ValueField(
                        label = "Prefix",
                        help = "Start with + for an international prefix, for example +91140. " +
                            "Without + it matches the start of a number from your own " +
                            "country, for example 140.",
                        value = value,
                        error = error,
                        onChange = { value = it; error = null; impact = null }
                    )

                    FirewallRuleType.COUNTRY_CODE -> ValueField(
                        label = "Country calling code",
                        help = "For example 1 or 44. This is based on the number's prefix, " +
                            "not on where the caller really is.",
                        value = value,
                        error = error,
                        onChange = { value = it; error = null; impact = null }
                    )

                    FirewallRuleType.INTERNATIONAL -> ValueField(
                        label = "Your country calling code (optional)",
                        help = "Blocks numbers with a different country calling code. " +
                            "Leave empty to use your phone's country" +
                            (homeRegion?.let { " ($it)" } ?: "") + ".",
                        value = value,
                        error = error,
                        onChange = { value = it; error = null; impact = null }
                    )

                    FirewallRuleType.PATTERN -> ValueField(
                        label = "Pattern",
                        help = "Digits, X for any digit, and * at the end for anything. " +
                            "Examples: +1900* or 98XXXXX210.",
                        value = value,
                        error = error,
                        onChange = { value = it; error = null; impact = null }
                    )

                    FirewallRuleType.REPEATED_CALLER -> {
                        OutlinedTextField(
                            value = threshold,
                            onValueChange = { threshold = it.filter(Char::isDigit); error = null },
                            label = { Text("Number of calls") },
                            singleLine = true,
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            modifier = Modifier.fillMaxWidth()
                        )
                        OutlinedTextField(
                            value = window,
                            onValueChange = { window = it.filter(Char::isDigit); error = null },
                            label = { Text("Within minutes") },
                            singleLine = true,
                            isError = error != null,
                            supportingText = error?.let { message -> { Text(message) } },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            modifier = Modifier.fillMaxWidth()
                        )
                        Text(
                            text = "Counted in memory only while this rule is on. " +
                                "Nothing is saved.",
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }

                    FirewallRuleType.HIDDEN_PRIVATE,
                    FirewallRuleType.HIDDEN_UNAVAILABLE -> Text(
                        text = "Many carriers do not tell Android whether a caller ID is private " +
                            "or unavailable, so this rule only works when your carrier reports it.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }

                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("Rule name (optional)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                if (type.needsContacts() && type != FirewallRuleType.REPEATED_CALLER) {
                    OutlinedButton(
                        onClick = {
                            scope.launch {
                                impact = when (val result = onPreview(draft())) {
                                    ContactImpact.NeedsPermission ->
                                        "Allow Contacts access in setup to preview this rule."
                                    ContactImpact.NotApplicable ->
                                        "Enter a valid rule first."
                                    is ContactImpact.Counts ->
                                        "${result.matching} of ${result.total} saved numbers match. " +
                                            "Saved contacts are never blocked by this rule."
                                }
                            }
                        }
                    ) { Text("Check against my contacts") }
                    impact?.let { Text(it, style = MaterialTheme.typography.bodyMedium) }
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        when (val result = onSave(draft())) {
                            RuleSaveResult.Saved -> onDismiss()
                            is RuleSaveResult.Invalid -> error = result.message
                        }
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}

@Composable
private fun ValueField(
    label: String,
    help: String,
    value: String,
    error: String?,
    onChange: (String) -> Unit
) {
    OutlinedTextField(
        value = value,
        onValueChange = onChange,
        label = { Text(label) },
        singleLine = true,
        isError = error != null,
        supportingText = { Text(error ?: help) },
        modifier = Modifier.fillMaxWidth()
    )
}

