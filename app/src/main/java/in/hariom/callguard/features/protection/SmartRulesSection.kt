package `in`.hariom.callguard.features.protection

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.ContactsPermissionStatus
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.features.setup.SetupViewModel
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.SectionHeader

@Composable
fun SmartRulesSection(
    viewModel: SmartRulesViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel()
) {
    val rules by viewModel.rules.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()

    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        SectionHeader("Smart mode rules")
        Text(
            text = "These rules apply in Smart mode. Strict mode always uses your emergency " +
                "numbers, blacklist, whitelist and saved contacts.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        PremiumCard {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                RuleSwitch(
                    title = "Block blacklisted numbers",
                    description = "Numbers on your blacklist are rejected.",
                    checked = rules.blacklistEnabled,
                    onChange = viewModel::setBlacklistEnabled
                )
                RuleSwitch(
                    title = "Allow whitelisted numbers",
                    description = "Numbers on your whitelist always ring.",
                    checked = rules.whitelistEnabled,
                    onChange = viewModel::setWhitelistEnabled
                )
                RuleSwitch(
                    title = "Block callers not in contacts",
                    description = "Unknown numbers are rejected. Needs Contacts access.",
                    checked = rules.blockUnknownCallers,
                    onChange = viewModel::setBlockUnknownCallers
                )
                if (rules.blockUnknownCallers && readiness.contacts != ContactsPermissionStatus.GRANTED) {
                    Text(
                        text = "Contacts access is off, so this rule cannot block anything " +
                            "until you allow it in setup.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.error
                    )
                }

                Text("If a number is on both lists", style = MaterialTheme.typography.titleMedium)
                PriorityOption(
                    label = "Blacklist wins: the call is blocked",
                    selected = rules.listPriority == ListPriority.BLACKLIST_FIRST,
                    onSelect = { viewModel.setListPriority(ListPriority.BLACKLIST_FIRST) }
                )
                PriorityOption(
                    label = "Whitelist wins: the call is allowed",
                    selected = rules.listPriority == ListPriority.WHITELIST_FIRST,
                    onSelect = { viewModel.setListPriority(ListPriority.WHITELIST_FIRST) }
                )
            }
        }
    }
}

@Composable
private fun RuleSwitch(
    title: String,
    description: String,
    checked: Boolean,
    onChange: (Boolean) -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .toggleable(value = checked, role = Role.Switch, onValueChange = onChange),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, style = MaterialTheme.typography.titleMedium)
            Text(
                text = description,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        Switch(checked = checked, onCheckedChange = null)
    }
}

@Composable
private fun PriorityOption(label: String, selected: Boolean, onSelect: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .selectable(selected = selected, role = Role.RadioButton, onClick = onSelect),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        RadioButton(selected = selected, onClick = null)
        Text(text = label, style = MaterialTheme.typography.bodyLarge)
    }
}
