package `in`.hariom.callguard.features.protection

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Block
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Security
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.features.setup.SetupViewModel
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.domain.model.StrictModePolicy
import `in`.hariom.callguard.ui.components.ProtectionPausedCard
import `in`.hariom.callguard.ui.components.ReadinessCard
import `in`.hariom.callguard.navigation.Routes
import `in`.hariom.callguard.ui.components.EngineNotice
import `in`.hariom.callguard.ui.components.NavRow
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import `in`.hariom.callguard.ui.components.StrictModeWarningDialog

@Composable
fun ProtectionScreen(
    onOpenScreen: (String) -> Unit,
    onOpenSetup: () -> Unit,
    viewModel: ProtectionViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()
    OnActivityResume { setupViewModel.refresh(false) }

    ScreenScaffold(title = "Protection") { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            PremiumCard {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Protection", style = MaterialTheme.typography.titleMedium)
                        Text(
                            text = if (state.enabled) "ON" else "OFF",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    Switch(checked = state.enabled, onCheckedChange = viewModel::setEnabled)
                }
            }

            ReadinessCard(readiness = readiness, onClick = onOpenSetup)

            if (StrictModePolicy.isPausedByMissingContacts(state.enabled, state.mode, readiness)) {
                ProtectionPausedCard(onOpenSetup = onOpenSetup)
            }

            EngineNotice()

            SectionHeader("Protection mode")
            ProtectionMode.entries.forEach { mode ->
                ModeCard(
                    mode = mode,
                    selected = state.mode == mode,
                    onSelect = { viewModel.setMode(mode) }
                )
            }

            SmartRulesSection()

            ProfilesSection(onApplyMode = viewModel::setMode)

            SectionHeader("Rules")
            NavRow(
                icon = Icons.Filled.CheckCircle,
                title = "Whitelist",
                subtitle = "Numbers that are always allowed",
                onClick = { onOpenScreen(Routes.WHITELIST) }
            )
            NavRow(
                icon = Icons.Filled.Block,
                title = "Blacklist",
                subtitle = "Numbers that are always blocked",
                onClick = { onOpenScreen(Routes.BLACKLIST) }
            )
            NavRow(
                icon = Icons.Filled.Security,
                title = "Firewall",
                subtitle = "Advanced number rules",
                onClick = { onOpenScreen(Routes.FIREWALL) }
            )
            NavRow(
                icon = Icons.Filled.Schedule,
                title = "Automation",
                subtitle = "Schedules and temporary protection",
                onClick = { onOpenScreen(Routes.AUTOMATION) }
            )
            NavRow(
                icon = Icons.Filled.Notifications,
                title = "WhatsApp",
                subtitle = "Hide messages and decline calls from unknown senders",
                onClick = { onOpenScreen(Routes.WHATSAPP) }
            )
        }
    }

    if (state.pendingStrictWarning) {
        StrictModeWarningDialog(
            onConfirm = viewModel::confirmPending,
            onDismiss = viewModel::dismissPending
        )
    }
}

@Composable
private fun ModeCard(mode: ProtectionMode, selected: Boolean, onSelect: () -> Unit) {
    val shape = RoundedCornerShape(20.dp)
    val borderColor = if (selected) {
        MaterialTheme.colorScheme.primary
    } else {
        MaterialTheme.colorScheme.outline.copy(alpha = 0.25f)
    }
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clip(shape)
            .selectable(selected = selected, role = Role.RadioButton, onClick = onSelect),
        shape = shape,
        border = BorderStroke(if (selected) 2.dp else 1.dp, borderColor),
        colors = CardDefaults.cardColors(
            containerColor = if (selected) {
                MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.35f)
            } else {
                MaterialTheme.colorScheme.surface
            }
        )
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Icon(
                imageVector = if (mode == ProtectionMode.STRICT) Icons.Filled.Lock else Icons.Filled.Tune,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary
            )
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(text = mode.label, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = mode.description,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            RadioButton(selected = selected, onClick = null)
        }
    }
}
