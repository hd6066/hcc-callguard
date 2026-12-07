package `in`.hariom.callguard.features.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Backup
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.SystemUpdate
import androidx.compose.material.icons.filled.PrivacyTip
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.navigation.Routes
import `in`.hariom.callguard.ui.components.NavRow
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import `in`.hariom.callguard.ui.theme.swatchColor

private val ThemeMode.label: String
    get() = when (this) {
        ThemeMode.SYSTEM -> "System"
        ThemeMode.DARK -> "Dark"
        ThemeMode.LIGHT -> "Light"
    }

private val AccentColor.label: String
    get() = when (this) {
        AccentColor.BLUE -> "Blue"
        AccentColor.PURPLE -> "Purple"
        AccentColor.TEAL -> "Teal"
    }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    onOpenScreen: (String) -> Unit,
    viewModel: SettingsViewModel = hiltViewModel()
) {
    val themeMode by viewModel.themeMode.collectAsStateWithLifecycle()
    val accent by viewModel.accentColor.collectAsStateWithLifecycle()

    ScreenScaffold(title = "Settings") { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            SectionHeader("Appearance")
            PremiumCard {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    Text("Theme", style = MaterialTheme.typography.titleMedium)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        ThemeMode.entries.forEach { option ->
                            FilterChip(
                                selected = themeMode == option,
                                onClick = { viewModel.setThemeMode(option) },
                                label = { Text(option.label) }
                            )
                        }
                    }
                    Text("Accent color", style = MaterialTheme.typography.titleMedium)
                    Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                        AccentColor.entries.forEach { option ->
                            AccentSwatch(
                                accent = option,
                                selected = accent == option,
                                onSelect = { viewModel.setAccentColor(option) }
                            )
                        }
                    }
                }
            }

            SectionHeader("More")
            NavRow(
                icon = Icons.Filled.Backup,
                title = "Backup & Restore",
                subtitle = "Export and import your data",
                onClick = { onOpenScreen(Routes.BACKUP) }
            )
            NavRow(
                icon = Icons.Filled.PrivacyTip,
                title = "Privacy & Security",
                subtitle = "Permissions and data on this device",
                onClick = { onOpenScreen(Routes.PRIVACY) }
            )
            NavRow(
                icon = Icons.Filled.SystemUpdate,
                title = "App updates",
                subtitle = "Check for a newer version",
                onClick = { onOpenScreen(Routes.UPDATE) }
            )
            NavRow(
                icon = Icons.Filled.Info,
                title = "About",
                subtitle = "Version and app information",
                onClick = { onOpenScreen(Routes.ABOUT) }
            )
        }
    }
}

@Composable
private fun AccentSwatch(accent: AccentColor, selected: Boolean, onSelect: () -> Unit) {
    Column(
        modifier = Modifier
            .selectable(selected = selected, role = Role.RadioButton, onClick = onSelect)
            .padding(4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Box(
            modifier = Modifier
                .size(44.dp)
                .clip(CircleShape)
                .background(accent.swatchColor)
                .then(
                    if (selected) {
                        Modifier.border(3.dp, MaterialTheme.colorScheme.onBackground, CircleShape)
                    } else {
                        Modifier
                    }
                ),
            contentAlignment = Alignment.Center
        ) {
            if (selected) {
                Icon(
                    imageVector = Icons.Filled.Check,
                    contentDescription = null,
                    tint = Color.White
                )
            }
        }
        Text(text = accent.label, style = MaterialTheme.typography.bodyMedium)
    }
}
