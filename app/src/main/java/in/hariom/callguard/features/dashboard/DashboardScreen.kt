package `in`.hariom.callguard.features.dashboard

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Block
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Security
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.features.protection.ProtectionViewModel
import `in`.hariom.callguard.features.setup.SetupViewModel
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.domain.model.StrictModePolicy
import `in`.hariom.callguard.features.automation.AutomationBanner
import `in`.hariom.callguard.ui.components.BarChart
import `in`.hariom.callguard.ui.components.BlockedCallRow
import `in`.hariom.callguard.ui.components.ProtectionPausedCard
import `in`.hariom.callguard.ui.components.ReadinessCard
import `in`.hariom.callguard.features.protection.label
import `in`.hariom.callguard.navigation.Routes
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.EngineNotice
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ProtectionToggle
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import `in`.hariom.callguard.ui.components.StatCard
import `in`.hariom.callguard.ui.components.StrictModeWarningDialog

@Composable
fun DashboardScreen(
    onOpenScreen: (String) -> Unit,
    onOpenTab: (String) -> Unit,
    onOpenSetup: () -> Unit,
    viewModel: ProtectionViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel(),
    dashboardViewModel: DashboardViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()
    val stats by dashboardViewModel.stats.collectAsStateWithLifecycle()
    val recent by dashboardViewModel.recent.collectAsStateWithLifecycle()
    val weekly by dashboardViewModel.weekly.collectAsStateWithLifecycle()
    OnActivityResume { setupViewModel.refresh(false) }

    ScreenScaffold(title = "HCC CALLGUARD") { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp)
        ) {
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                ProtectionToggle(enabled = state.enabled, onToggle = viewModel::setEnabled)
                Text(
                    text = if (state.enabled) "Protection ON" else "Protection OFF",
                    style = MaterialTheme.typography.headlineMedium
                )
                Text(
                    text = "Mode: ${state.mode.label}",
                    style = MaterialTheme.typography.bodyLarge,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }

            ReadinessCard(readiness = readiness, onClick = onOpenSetup)

            if (StrictModePolicy.isPausedByMissingContacts(state.enabled, state.mode, readiness)) {
                ProtectionPausedCard(onOpenSetup = onOpenSetup)
            }

            AutomationBanner(onOpen = { onOpenScreen(Routes.AUTOMATION) })

            EngineNotice()

            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                StatCard(
                    value = stats.blockedToday.toString(),
                    label = "Blocked today",
                    modifier = Modifier.weight(1f)
                )
                StatCard(
                    value = stats.totalBlocked.toString(),
                    label = "Total blocked",
                    modifier = Modifier.weight(1f)
                )
                StatCard(
                    value = stats.trusted.toString(),
                    label = "Trusted",
                    modifier = Modifier.weight(1f)
                )
            }

            SectionHeader("Recent blocked calls")
            PremiumCard {
                if (recent.isEmpty()) {
                    EmptyState(
                        icon = Icons.Filled.Block,
                        title = "No blocked calls yet",
                        description = "Blocked calls will appear here with the reason and the " +
                            "rule that caused each decision."
                    )
                } else {
                    recent.forEach { call -> BlockedCallRow(call = call) }
                }
                TextButton(
                    onClick = { onOpenTab(Routes.HISTORY) },
                    modifier = Modifier
                        .align(Alignment.CenterHorizontally)
                        .padding(bottom = 8.dp)
                ) { Text("Open history") }
            }

            SectionHeader("Quick actions")
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                QuickActionCard(
                    icon = Icons.Filled.CheckCircle,
                    title = "Whitelist",
                    onClick = { onOpenScreen(Routes.WHITELIST) },
                    modifier = Modifier.weight(1f)
                )
                QuickActionCard(
                    icon = Icons.Filled.Block,
                    title = "Blacklist",
                    onClick = { onOpenScreen(Routes.BLACKLIST) },
                    modifier = Modifier.weight(1f)
                )
            }
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                QuickActionCard(
                    icon = Icons.Filled.Security,
                    title = "Firewall",
                    onClick = { onOpenScreen(Routes.FIREWALL) },
                    modifier = Modifier.weight(1f)
                )
                QuickActionCard(
                    icon = Icons.Filled.Schedule,
                    title = "Automation",
                    onClick = { onOpenScreen(Routes.AUTOMATION) },
                    modifier = Modifier.weight(1f)
                )
            }

            SectionHeader("Statistics")
            PremiumCard {
                if (weekly.sumOf { it.count } == 0) {
                    EmptyState(
                        icon = Icons.Filled.BarChart,
                        title = "Nothing blocked in the last 7 days",
                        description = "Charts appear here once HCC CALLGUARD has blocked calls."
                    )
                } else {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text("Blocked per day, last 7 days", style = MaterialTheme.typography.titleMedium)
                        BarChart(
                            buckets = weekly,
                            description = "Bar chart of blocked calls per day for the last 7 days, " +
                                "${weekly.sumOf { it.count }} in total"
                        )
                    }
                }
                TextButton(
                    onClick = { onOpenTab(Routes.ANALYTICS) },
                    modifier = Modifier
                        .align(Alignment.CenterHorizontally)
                        .padding(bottom = 8.dp)
                ) { Text("Open analytics") }
            }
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
private fun QuickActionCard(
    icon: ImageVector,
    title: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    PremiumCard(modifier = modifier, onClick = onClick) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary
            )
            Text(text = title, style = MaterialTheme.typography.titleMedium)
        }
    }
}
