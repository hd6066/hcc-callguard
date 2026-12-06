#!/usr/bin/env bash
# HCC CALLGUARD - Phase 1 generator (Premium UI & Navigation).
# Run from the repo root (~/hcc-callguard) after Phase 0 has built successfully.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -f "$B/MainActivity.kt" ]; then
  echo "ERROR: Phase 0 files not found. Run this inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/features/dashboard" ]; then
  echo "ERROR: Phase 1 already applied. Not overwriting."; exit 1
fi

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

# ---------------------------------------------------------------- Gradle: icons + version
grep -q "material-icons-extended" gradle/libs.versions.toml || \
  sed -i '/^compose-material3 = /a compose-material-icons-extended = { group = "androidx.compose.material", name = "material-icons-extended" }' gradle/libs.versions.toml
grep -q "material.icons.extended" app/build.gradle.kts || \
  sed -i '/implementation(libs.compose.material3)/a\    implementation(libs.compose.material.icons.extended)' app/build.gradle.kts
sed -i 's/versionCode = 1$/versionCode = 2/; s/versionName = "0.1.0"/versionName = "0.2.0"/' app/build.gradle.kts

# Phase 0 placeholder screen is replaced by the real screens.
rm -f "$B/features/home/HomeScreen.kt"
rmdir "$B/features/home" 2>/dev/null || true

# ---------------------------------------------------------------- domain
w $B/domain/model/AccentColor.kt <<'EOF'
package `in`.hariom.callguard.domain.model

enum class AccentColor {
    BLUE,
    PURPLE,
    TEAL;

    companion object {
        /** Unknown or missing values fall back to [BLUE]. */
        fun fromName(name: String?): AccentColor =
            entries.firstOrNull { it.name == name } ?: BLUE
    }
}
EOF

w $B/domain/model/ProtectionMode.kt <<'EOF'
package `in`.hariom.callguard.domain.model

enum class ProtectionMode {
    STRICT,
    SMART;

    companion object {
        /** Unknown or missing values fall back to the less aggressive [SMART]. */
        fun fromName(name: String?): ProtectionMode =
            entries.firstOrNull { it.name == name } ?: SMART
    }
}
EOF

w $B/domain/model/StrictModePolicy.kt <<'EOF'
package `in`.hariom.callguard.domain.model

/** Decides when the user must confirm Strict mode before it takes effect. */
object StrictModePolicy {

    /**
     * True only when the requested change makes Strict protection newly active,
     * that is, protection ON together with Strict mode, which was not already the case.
     */
    fun becomesActive(
        wasEnabled: Boolean,
        wasMode: ProtectionMode,
        nowEnabled: Boolean,
        nowMode: ProtectionMode
    ): Boolean {
        val wasStrictActive = wasEnabled && wasMode == ProtectionMode.STRICT
        val nowStrictActive = nowEnabled && nowMode == ProtectionMode.STRICT
        return nowStrictActive && !wasStrictActive
    }
}
EOF

w $B/domain/repository/SettingsRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ThemeMode
import kotlinx.coroutines.flow.Flow

interface SettingsRepository {
    val themeMode: Flow<ThemeMode>
    val accentColor: Flow<AccentColor>
    val protectionMode: Flow<ProtectionMode>
    val protectionEnabled: Flow<Boolean>
    val onboardingCompleted: Flow<Boolean>

    suspend fun setThemeMode(mode: ThemeMode)
    suspend fun setAccentColor(accent: AccentColor)
    suspend fun setProtectionMode(mode: ProtectionMode)
    suspend fun setProtectionEnabled(enabled: Boolean)
    suspend fun setOnboardingCompleted(completed: Boolean)
}
EOF

# ---------------------------------------------------------------- data
w $B/data/settings/SettingsRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.settings

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.domain.repository.SettingsRepository
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.map

@Singleton
class SettingsRepositoryImpl @Inject constructor(
    private val dataStore: DataStore<Preferences>
) : SettingsRepository {

    private val preferences: Flow<Preferences> = dataStore.data.catch { error ->
        if (error is IOException) emit(emptyPreferences()) else throw error
    }

    override val themeMode: Flow<ThemeMode> =
        preferences.map { ThemeMode.fromName(it[KEY_THEME_MODE]) }

    override val accentColor: Flow<AccentColor> =
        preferences.map { AccentColor.fromName(it[KEY_ACCENT_COLOR]) }

    override val protectionMode: Flow<ProtectionMode> =
        preferences.map { ProtectionMode.fromName(it[KEY_PROTECTION_MODE]) }

    override val protectionEnabled: Flow<Boolean> =
        preferences.map { it[KEY_PROTECTION_ENABLED] ?: false }

    override val onboardingCompleted: Flow<Boolean> =
        preferences.map { it[KEY_ONBOARDING_COMPLETED] ?: false }

    override suspend fun setThemeMode(mode: ThemeMode) {
        dataStore.edit { it[KEY_THEME_MODE] = mode.name }
    }

    override suspend fun setAccentColor(accent: AccentColor) {
        dataStore.edit { it[KEY_ACCENT_COLOR] = accent.name }
    }

    override suspend fun setProtectionMode(mode: ProtectionMode) {
        dataStore.edit { it[KEY_PROTECTION_MODE] = mode.name }
    }

    override suspend fun setProtectionEnabled(enabled: Boolean) {
        dataStore.edit { it[KEY_PROTECTION_ENABLED] = enabled }
    }

    override suspend fun setOnboardingCompleted(completed: Boolean) {
        dataStore.edit { it[KEY_ONBOARDING_COMPLETED] = completed }
    }

    private companion object {
        val KEY_THEME_MODE = stringPreferencesKey("theme_mode")
        val KEY_ACCENT_COLOR = stringPreferencesKey("accent_color")
        val KEY_PROTECTION_MODE = stringPreferencesKey("protection_mode")
        val KEY_PROTECTION_ENABLED = booleanPreferencesKey("protection_enabled")
        val KEY_ONBOARDING_COMPLETED = booleanPreferencesKey("onboarding_completed")
    }
}
EOF

# ---------------------------------------------------------------- theme
w $B/ui/theme/Color.kt <<'EOF'
package `in`.hariom.callguard.ui.theme

import androidx.compose.ui.graphics.Color

// Premium dark: navy / near-black with blue and purple accents.
val NavyBlack = Color(0xFF070B16)
val NavySurface = Color(0xFF0E1426)
val NavySurfaceVariant = Color(0xFF1A2238)
val AccentBlueDark = Color(0xFF7C9CFF)
val AccentPurpleDark = Color(0xFFB59CFF)

// Premium light.
val CloudWhite = Color(0xFFF6F8FD)
val LightSurfaceVariant = Color(0xFFE6EAF6)
val AccentBlueLight = Color(0xFF2F5BFF)
val AccentPurpleLight = Color(0xFF6D4AFF)

// Status colors.
val StatusGreen = Color(0xFF3DDC97)
val StatusAmber = Color(0xFFFFB84D)
val StatusRed = Color(0xFFFF6B6B)
EOF

w $B/ui/theme/Theme.kt <<'EOF'
package `in`.hariom.callguard.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ThemeMode

private val DarkColors = darkColorScheme(
    primary = AccentBlueDark,
    onPrimary = Color(0xFF04102E),
    primaryContainer = Color(0xFF1B2F6B),
    onPrimaryContainer = Color(0xFFDCE5FF),
    secondary = AccentPurpleDark,
    onSecondary = Color(0xFF1E0B52),
    secondaryContainer = Color(0xFF3A2A7A),
    onSecondaryContainer = Color(0xFFE8DEFF),
    background = NavyBlack,
    onBackground = Color(0xFFE6E9F5),
    surface = NavySurface,
    onSurface = Color(0xFFE6E9F5),
    surfaceVariant = NavySurfaceVariant,
    onSurfaceVariant = Color(0xFFB4BCD6),
    outline = Color(0xFF59627F)
)

private val LightColors = lightColorScheme(
    primary = AccentBlueLight,
    onPrimary = Color.White,
    primaryContainer = Color(0xFFDCE5FF),
    onPrimaryContainer = Color(0xFF001A63),
    secondary = AccentPurpleLight,
    onSecondary = Color.White,
    secondaryContainer = Color(0xFFE8DEFF),
    onSecondaryContainer = Color(0xFF22005C),
    background = CloudWhite,
    onBackground = Color(0xFF12172A),
    surface = Color.White,
    onSurface = Color(0xFF12172A),
    surfaceVariant = LightSurfaceVariant,
    onSurfaceVariant = Color(0xFF444B66),
    outline = Color(0xFF747B96)
)

/** Mid-tone color shown in the accent picker, readable on both themes. */
val AccentColor.swatchColor: Color
    get() = when (this) {
        AccentColor.BLUE -> Color(0xFF4F7BFF)
        AccentColor.PURPLE -> Color(0xFF8B6BFF)
        AccentColor.TEAL -> Color(0xFF1FB5A0)
    }

private fun AccentColor.primary(dark: Boolean): Color = when (this) {
    AccentColor.BLUE -> if (dark) AccentBlueDark else AccentBlueLight
    AccentColor.PURPLE -> if (dark) AccentPurpleDark else AccentPurpleLight
    AccentColor.TEAL -> if (dark) Color(0xFF4DD6C1) else Color(0xFF00796B)
}

private fun AccentColor.container(dark: Boolean): Color = when (this) {
    AccentColor.BLUE -> if (dark) Color(0xFF1B2F6B) else Color(0xFFDCE5FF)
    AccentColor.PURPLE -> if (dark) Color(0xFF3A2A7A) else Color(0xFFE8DEFF)
    AccentColor.TEAL -> if (dark) Color(0xFF0B4F47) else Color(0xFFC7F5EE)
}

private fun AccentColor.onContainer(dark: Boolean): Color = when (this) {
    AccentColor.BLUE -> if (dark) Color(0xFFDCE5FF) else Color(0xFF001A63)
    AccentColor.PURPLE -> if (dark) Color(0xFFE8DEFF) else Color(0xFF22005C)
    AccentColor.TEAL -> if (dark) Color(0xFFC7F5EE) else Color(0xFF00201C)
}

private fun buildScheme(dark: Boolean, accent: AccentColor): ColorScheme {
    val base = if (dark) DarkColors else LightColors
    return base.copy(
        primary = accent.primary(dark),
        onPrimary = if (dark) Color(0xFF04102E) else Color.White,
        primaryContainer = accent.container(dark),
        onPrimaryContainer = accent.onContainer(dark)
    )
}

@Composable
fun ThemeMode.useDarkTheme(): Boolean = when (this) {
    ThemeMode.SYSTEM -> isSystemInDarkTheme()
    ThemeMode.DARK -> true
    ThemeMode.LIGHT -> false
}

@Composable
fun CallGuardTheme(
    themeMode: ThemeMode = ThemeMode.SYSTEM,
    accent: AccentColor = AccentColor.BLUE,
    content: @Composable () -> Unit
) {
    val dark = themeMode.useDarkTheme()
    val scheme = remember(dark, accent) { buildScheme(dark, accent) }
    MaterialTheme(
        colorScheme = scheme,
        typography = CallGuardTypography,
        content = content
    )
}
EOF

# ---------------------------------------------------------------- shared UI components
w $B/ui/components/Insets.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.ui.unit.dp

/** The root scaffold applies system insets once; nested scaffolds and bars use none. */
val NoInsets = WindowInsets(0.dp, 0.dp, 0.dp, 0.dp)
EOF

w $B/ui/components/ScreenScaffold.kt <<'EOF'
@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color

@Composable
fun ScreenScaffold(
    title: String,
    modifier: Modifier = Modifier,
    onBack: (() -> Unit)? = null,
    content: @Composable (PaddingValues) -> Unit
) {
    Scaffold(
        modifier = modifier.fillMaxSize(),
        containerColor = Color.Transparent,
        contentWindowInsets = NoInsets,
        topBar = {
            TopAppBar(
                title = { Text(text = title, style = MaterialTheme.typography.titleLarge) },
                navigationIcon = {
                    if (onBack != null) {
                        IconButton(onClick = onBack) {
                            Icon(
                                imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                                contentDescription = "Back"
                            )
                        }
                    }
                },
                windowInsets = NoInsets,
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.Transparent)
            )
        },
        content = content
    )
}
EOF

w $B/ui/components/PremiumCard.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

@Composable
fun PremiumCard(
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)? = null,
    containerColor: Color = MaterialTheme.colorScheme.surface,
    borderColor: Color = MaterialTheme.colorScheme.outline.copy(alpha = 0.25f),
    borderWidth: Dp = 1.dp,
    content: @Composable ColumnScope.() -> Unit
) {
    val shape = RoundedCornerShape(20.dp)
    val clickModifier = if (onClick != null) {
        Modifier
            .clip(shape)
            .clickable(role = Role.Button, onClick = onClick)
    } else {
        Modifier
    }
    Card(
        modifier = modifier.then(clickModifier),
        shape = shape,
        colors = CardDefaults.cardColors(containerColor = containerColor),
        border = BorderStroke(borderWidth, borderColor),
        content = content
    )
}
EOF

w $B/ui/components/Sections.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Info
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp

@Composable
fun SectionHeader(title: String, modifier: Modifier = Modifier) {
    Text(
        text = title,
        style = MaterialTheme.typography.titleMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = modifier.semantics { heading() }
    )
}

@Composable
fun StatCard(value: String, label: String, modifier: Modifier = Modifier) {
    PremiumCard(modifier = modifier) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text(
                text = value,
                style = MaterialTheme.typography.headlineMedium,
                color = MaterialTheme.colorScheme.primary
            )
            Text(
                text = label,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
fun NavRow(
    icon: ImageVector,
    title: String,
    subtitle: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    PremiumCard(modifier = modifier, onClick = onClick) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary
            )
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(text = title, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            Icon(
                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

/** Honest status note: protection preferences are saved, the engine comes later. */
@Composable
fun EngineNotice(modifier: Modifier = Modifier) {
    PremiumCard(
        modifier = modifier,
        containerColor = MaterialTheme.colorScheme.secondaryContainer.copy(alpha = 0.5f),
        borderColor = MaterialTheme.colorScheme.secondary.copy(alpha = 0.4f)
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.Top
        ) {
            Icon(
                imageVector = Icons.Filled.Info,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.secondary
            )
            Text(
                text = "Preview build: the call screening engine is not active yet. " +
                    "Your protection choice is saved, but no calls are screened or blocked.",
                style = MaterialTheme.typography.bodyMedium
            )
        }
    }
}

/** Standard layout for a screen that has no data yet. */
@Composable
fun FeatureEmptyScreen(
    title: String,
    icon: ImageVector,
    emptyTitle: String,
    emptyDescription: String,
    onBack: (() -> Unit)? = null
) {
    ScreenScaffold(title = title, onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.Center
        ) {
            EmptyState(icon = icon, title = emptyTitle, description = emptyDescription)
        }
    }
}
EOF

w $B/ui/components/EmptyState.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

@Composable
fun EmptyState(
    icon: ImageVector,
    title: String,
    description: String,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(
            modifier = Modifier
                .size(72.dp)
                .clip(CircleShape)
                .background(MaterialTheme.colorScheme.primaryContainer),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onPrimaryContainer,
                modifier = Modifier.size(32.dp)
            )
        }
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            textAlign = TextAlign.Center
        )
        Text(
            text = description,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center
        )
    }
}
EOF

w $B/ui/components/ProtectionToggle.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp

/** Large animated protection switch. It reports the requested state; the caller persists it. */
@Composable
fun ProtectionToggle(
    enabled: Boolean,
    onToggle: (Boolean) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = MaterialTheme.colorScheme
    val coreColor by animateColorAsState(
        targetValue = if (enabled) colors.primary else colors.surfaceVariant,
        animationSpec = tween(350),
        label = "protectionCore"
    )
    val iconColor by animateColorAsState(
        targetValue = if (enabled) colors.onPrimary else colors.onSurfaceVariant,
        animationSpec = tween(350),
        label = "protectionIcon"
    )
    val ringAlpha by animateFloatAsState(
        targetValue = if (enabled) 0.22f else 0f,
        animationSpec = tween(450),
        label = "protectionRing"
    )
    val pulseTransition = rememberInfiniteTransition(label = "protectionPulse")
    val pulse by pulseTransition.animateFloat(
        initialValue = 1f,
        targetValue = 1.07f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1600, easing = FastOutSlowInEasing),
            repeatMode = RepeatMode.Reverse
        ),
        label = "pulse"
    )

    Box(modifier = modifier.size(220.dp), contentAlignment = Alignment.Center) {
        Box(
            modifier = Modifier
                .size(220.dp)
                .scale(if (enabled) pulse else 1f)
                .background(colors.primary.copy(alpha = ringAlpha), CircleShape)
        )
        Box(
            modifier = Modifier
                .size(170.dp)
                .clip(CircleShape)
                .background(coreColor)
                .semantics { contentDescription = "Protection" }
                .toggleable(
                    value = enabled,
                    role = Role.Switch,
                    onValueChange = onToggle
                ),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = Icons.Filled.Shield,
                contentDescription = null,
                tint = iconColor,
                modifier = Modifier.size(72.dp)
            )
        }
    }
}
EOF

w $B/ui/components/StrictModeWarningDialog.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable

@Composable
fun StrictModeWarningDialog(onConfirm: () -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        icon = { Icon(Icons.Filled.Lock, contentDescription = null) },
        title = { Text("Enable Strict mode?") },
        text = {
            Text(
                "Strict mode is designed to block every caller that is not saved in your " +
                    "contacts or marked as trusted. That can include doctors, delivery staff, " +
                    "banks and family members calling from new numbers. " +
                    "Only continue if you accept this."
            )
        },
        confirmButton = { TextButton(onClick = onConfirm) { Text("Enable Strict") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}
EOF

# ---------------------------------------------------------------- view models
w $B/ui/MainViewModel.kt <<'EOF'
package `in`.hariom.callguard.ui

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn

/** Activity-level state: only what the app theme needs. */
@HiltViewModel
class MainViewModel @Inject constructor(
    settings: SettingsRepository
) : ViewModel() {

    val themeMode: StateFlow<ThemeMode> = settings.themeMode.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = ThemeMode.SYSTEM
    )

    val accentColor: StateFlow<AccentColor> = settings.accentColor.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = AccentColor.BLUE
    )
}
EOF

w $B/features/protection/ProtectionViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.protection

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.StrictModePolicy
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class ProtectionUiState(
    val enabled: Boolean = false,
    val mode: ProtectionMode = ProtectionMode.SMART,
    val pendingStrictWarning: Boolean = false
)

@HiltViewModel
class ProtectionViewModel @Inject constructor(
    private val settings: SettingsRepository
) : ViewModel() {

    private val pending = MutableStateFlow<Pair<Boolean, ProtectionMode>?>(null)

    val uiState: StateFlow<ProtectionUiState> = combine(
        settings.protectionEnabled,
        settings.protectionMode,
        pending
    ) { enabled, mode, pendingChange ->
        ProtectionUiState(enabled, mode, pendingChange != null)
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = ProtectionUiState()
    )

    fun setEnabled(enabled: Boolean) = request(enabled, uiState.value.mode)

    fun setMode(mode: ProtectionMode) = request(uiState.value.enabled, mode)

    fun confirmPending() {
        pending.value?.let { (enabled, mode) -> apply(enabled, mode) }
        pending.value = null
    }

    fun dismissPending() {
        pending.value = null
    }

    private fun request(enabled: Boolean, mode: ProtectionMode) {
        val current = uiState.value
        if (StrictModePolicy.becomesActive(current.enabled, current.mode, enabled, mode)) {
            pending.value = enabled to mode
        } else {
            apply(enabled, mode)
        }
    }

    private fun apply(enabled: Boolean, mode: ProtectionMode) {
        viewModelScope.launch {
            settings.setProtectionMode(mode)
            settings.setProtectionEnabled(enabled)
        }
    }
}
EOF

w $B/features/protection/ProtectionModeText.kt <<'EOF'
package `in`.hariom.callguard.features.protection

import `in`.hariom.callguard.domain.model.ProtectionMode

val ProtectionMode.label: String
    get() = when (this) {
        ProtectionMode.STRICT -> "Strict"
        ProtectionMode.SMART -> "Smart"
    }

val ProtectionMode.description: String
    get() = when (this) {
        ProtectionMode.STRICT ->
            "Blocks numbers that are not saved in your contacts. " +
                "Trusted numbers are allowed. Blacklisted numbers stay blocked."
        ProtectionMode.SMART ->
            "Follows your whitelist, blacklist and firewall rules. " +
                "Your rules are never changed silently."
    }
EOF

w $B/features/settings/SettingsViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.settings

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class SettingsViewModel @Inject constructor(
    private val settings: SettingsRepository
) : ViewModel() {

    val themeMode: StateFlow<ThemeMode> = settings.themeMode.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = ThemeMode.SYSTEM
    )

    val accentColor: StateFlow<AccentColor> = settings.accentColor.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = AccentColor.BLUE
    )

    fun setThemeMode(mode: ThemeMode) {
        viewModelScope.launch { settings.setThemeMode(mode) }
    }

    fun setAccentColor(accent: AccentColor) {
        viewModelScope.launch { settings.setAccentColor(accent) }
    }
}
EOF

w $B/features/splash/SplashViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.splash

import androidx.lifecycle.ViewModel
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.first

@HiltViewModel
class SplashViewModel @Inject constructor(
    private val settings: SettingsRepository
) : ViewModel() {

    suspend fun isOnboardingCompleted(): Boolean = settings.onboardingCompleted.first()
}
EOF

w $B/features/onboarding/OnboardingViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.onboarding

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Inject
import kotlinx.coroutines.launch

@HiltViewModel
class OnboardingViewModel @Inject constructor(
    private val settings: SettingsRepository
) : ViewModel() {

    /** Saves completion first, then reports back so navigation happens after it is stored. */
    fun complete(onDone: () -> Unit) {
        viewModelScope.launch {
            settings.setOnboardingCompleted(true)
            onDone()
        }
    }
}
EOF

# ---------------------------------------------------------------- features: splash, onboarding
w $B/features/splash/SplashScreen.kt <<'EOF'
package `in`.hariom.callguard.features.splash

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import kotlinx.coroutines.delay

@Composable
fun SplashScreen(
    onFinished: (onboardingCompleted: Boolean) -> Unit,
    viewModel: SplashViewModel = hiltViewModel()
) {
    var visible by remember { mutableStateOf(false) }
    val alpha by animateFloatAsState(
        targetValue = if (visible) 1f else 0f,
        animationSpec = tween(700),
        label = "splashAlpha"
    )
    val scale by animateFloatAsState(
        targetValue = if (visible) 1f else 0.85f,
        animationSpec = tween(700),
        label = "splashScale"
    )

    LaunchedEffect(Unit) {
        visible = true
        delay(1300)
        onFinished(viewModel.isOnboardingCompleted())
    }

    val colors = MaterialTheme.colorScheme
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(listOf(colors.background, colors.surface))),
        contentAlignment = Alignment.Center
    ) {
        Column(
            modifier = Modifier
                .scale(scale)
                .alpha(alpha),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(112.dp)
                    .clip(CircleShape)
                    .background(colors.primaryContainer),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Filled.Shield,
                    contentDescription = null,
                    tint = colors.primary,
                    modifier = Modifier.size(56.dp)
                )
            }
            Text(
                text = "HCC CALLGUARD",
                style = MaterialTheme.typography.headlineMedium,
                color = colors.onBackground
            )
            Text(
                text = "Offline-first call protection",
                style = MaterialTheme.typography.bodyLarge,
                color = colors.onSurfaceVariant
            )
        }
    }
}
EOF

w $B/features/onboarding/OnboardingScreen.kt <<'EOF'
package `in`.hariom.callguard.features.onboarding

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import kotlinx.coroutines.launch

private data class OnboardingPage(
    val icon: ImageVector,
    val title: String,
    val body: String
)

private val pages = listOf(
    OnboardingPage(
        icon = Icons.Filled.Shield,
        title = "Call protection on your terms",
        body = "HCC CALLGUARD is built to screen incoming calls using rules that you control. " +
            "Nothing is switched on without your approval."
    ),
    OnboardingPage(
        icon = Icons.Filled.Lock,
        title = "Offline first",
        body = "The app is designed to work without internet access. " +
            "Your contacts, numbers and history are meant to stay on this device."
    ),
    OnboardingPage(
        icon = Icons.Filled.Tune,
        title = "Strict and Smart modes",
        body = "Strict allows only your contacts and trusted numbers. " +
            "Smart follows the whitelist, blacklist and firewall rules you set. " +
            "Your rules never change silently."
    )
)

@Composable
fun OnboardingScreen(
    onFinished: () -> Unit,
    viewModel: OnboardingViewModel = hiltViewModel()
) {
    val pagerState = rememberPagerState(pageCount = { pages.size })
    val scope = rememberCoroutineScope()
    val isLast = pagerState.currentPage == pages.lastIndex

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 24.dp, vertical = 16.dp)
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(48.dp),
            contentAlignment = Alignment.CenterEnd
        ) {
            if (!isLast) {
                TextButton(onClick = { viewModel.complete(onFinished) }) { Text("Skip") }
            }
        }

        HorizontalPager(
            state = pagerState,
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
        ) { index ->
            OnboardingPageContent(pages[index])
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 16.dp),
            horizontalArrangement = Arrangement.Center,
            verticalAlignment = Alignment.CenterVertically
        ) {
            repeat(pages.size) { index ->
                val selected = pagerState.currentPage == index
                val dotWidth by animateDpAsState(
                    targetValue = if (selected) 24.dp else 8.dp,
                    label = "dotWidth"
                )
                Box(
                    modifier = Modifier
                        .padding(horizontal = 4.dp)
                        .height(8.dp)
                        .width(dotWidth)
                        .clip(CircleShape)
                        .background(
                            if (selected) MaterialTheme.colorScheme.primary
                            else MaterialTheme.colorScheme.outline.copy(alpha = 0.5f)
                        )
                )
            }
        }

        Button(
            onClick = {
                if (isLast) {
                    viewModel.complete(onFinished)
                } else {
                    scope.launch { pagerState.animateScrollToPage(pagerState.currentPage + 1) }
                }
            },
            modifier = Modifier
                .fillMaxWidth()
                .height(52.dp)
        ) {
            Text(if (isLast) "Get started" else "Next")
        }
    }
}

@Composable
private fun OnboardingPageContent(page: OnboardingPage) {
    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Box(
            modifier = Modifier
                .size(128.dp)
                .clip(CircleShape)
                .background(MaterialTheme.colorScheme.primaryContainer),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = page.icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onPrimaryContainer,
                modifier = Modifier.size(56.dp)
            )
        }
        Text(
            text = page.title,
            style = MaterialTheme.typography.headlineMedium,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(top = 32.dp)
        )
        Text(
            text = page.body,
            style = MaterialTheme.typography.bodyLarge,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(top = 16.dp)
        )
    }
}
EOF

# ---------------------------------------------------------------- features: dashboard
w $B/features/dashboard/DashboardScreen.kt <<'EOF'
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
    viewModel: ProtectionViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()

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

            EngineNotice()

            // No blocking engine exists yet, so these counters are genuinely zero.
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                StatCard(value = "0", label = "Blocked today", modifier = Modifier.weight(1f))
                StatCard(value = "0", label = "Total blocked", modifier = Modifier.weight(1f))
                StatCard(value = "0", label = "Trusted", modifier = Modifier.weight(1f))
            }

            SectionHeader("Recent blocked calls")
            PremiumCard {
                EmptyState(
                    icon = Icons.Filled.Block,
                    title = "No blocked calls yet",
                    description = "Blocked calls will appear here with the reason and the rule " +
                        "that caused each decision."
                )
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
                EmptyState(
                    icon = Icons.Filled.BarChart,
                    title = "No statistics yet",
                    description = "Charts appear here once HCC CALLGUARD has blocked calls."
                )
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
EOF

# ---------------------------------------------------------------- features: protection
w $B/features/protection/ProtectionScreen.kt <<'EOF'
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
    viewModel: ProtectionViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()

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

            EngineNotice()

            SectionHeader("Protection mode")
            ProtectionMode.entries.forEach { mode ->
                ModeCard(
                    mode = mode,
                    selected = state.mode == mode,
                    onSelect = { viewModel.setMode(mode) }
                )
            }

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
EOF

# ---------------------------------------------------------------- features: list-style screens (empty states)
w $B/features/history/HistoryScreen.kt <<'EOF'
package `in`.hariom.callguard.features.history

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.History
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun HistoryScreen() {
    FeatureEmptyScreen(
        title = "Blocked History",
        icon = Icons.Filled.History,
        emptyTitle = "No blocked calls yet",
        emptyDescription = "Calls blocked by HCC CALLGUARD will be listed here with the date, " +
            "reason and rule. History is kept only on this device."
    )
}
EOF

w $B/features/whitelist/WhitelistScreen.kt <<'EOF'
package `in`.hariom.callguard.features.whitelist

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun WhitelistScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Whitelist",
        icon = Icons.Filled.CheckCircle,
        emptyTitle = "No trusted numbers",
        emptyDescription = "Numbers you trust will always be allowed. " +
            "Whitelist management is not available in this version yet.",
        onBack = onBack
    )
}
EOF

w $B/features/blacklist/BlacklistScreen.kt <<'EOF'
package `in`.hariom.callguard.features.blacklist

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Block
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun BlacklistScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Blacklist",
        icon = Icons.Filled.Block,
        emptyTitle = "No blocked numbers",
        emptyDescription = "Numbers you block manually will be listed here. " +
            "Blacklist management is not available in this version yet.",
        onBack = onBack
    )
}
EOF

w $B/features/firewall/FirewallScreen.kt <<'EOF'
package `in`.hariom.callguard.features.firewall

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Security
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun FirewallScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Firewall",
        icon = Icons.Filled.Security,
        emptyTitle = "No firewall rules",
        emptyDescription = "Advanced rules, such as number prefixes, will be created here. " +
            "Firewall rules are not available in this version yet.",
        onBack = onBack
    )
}
EOF

w $B/features/automation/AutomationScreen.kt <<'EOF'
package `in`.hariom.callguard.features.automation

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Schedule
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun AutomationScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Automation",
        icon = Icons.Filled.Schedule,
        emptyTitle = "No schedules",
        emptyDescription = "Protection schedules and temporary protection will be set up here. " +
            "Automation is not available in this version yet.",
        onBack = onBack
    )
}
EOF

w $B/features/analytics/AnalyticsScreen.kt <<'EOF'
package `in`.hariom.callguard.features.analytics

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.BarChart
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun AnalyticsScreen() {
    FeatureEmptyScreen(
        title = "Analytics",
        icon = Icons.Filled.BarChart,
        emptyTitle = "No data to show",
        emptyDescription = "Statistics are calculated from blocked calls recorded on this device. " +
            "Nothing has been recorded yet."
    )
}
EOF

w $B/features/backup/BackupRestoreScreen.kt <<'EOF'
package `in`.hariom.callguard.features.backup

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Backup
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun BackupRestoreScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Backup & Restore",
        icon = Icons.Filled.Backup,
        emptyTitle = "Backup is not available yet",
        emptyDescription = "Local backup and restore is planned. It will use the Android " +
            "file picker, so no broad storage permission will be needed.",
        onBack = onBack
    )
}
EOF

# ---------------------------------------------------------------- features: privacy, settings, about
w $B/features/privacy/PrivacySecurityScreen.kt <<'EOF'
package `in`.hariom.callguard.features.privacy

import android.content.pm.PackageManager
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader

@Composable
fun PrivacySecurityScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    // Read from the installed app, so this list always matches the real manifest.
    val permissions = remember {
        runCatching {
            context.packageManager
                .getPackageInfo(context.packageName, PackageManager.GET_PERMISSIONS)
                .requestedPermissions
                ?.toList()
        }.getOrNull().orEmpty()
    }
    val internetRequested = "android.permission.INTERNET" in permissions

    ScreenScaffold(title = "Privacy & Security", onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            SectionHeader("Data on this device")
            PremiumCard {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text("Local storage only", style = MaterialTheme.typography.titleMedium)
                    Text(
                        text = "HCC CALLGUARD currently stores only your app preferences " +
                            "(theme, accent color and protection choice) on this device.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }

            SectionHeader("Internet access")
            PremiumCard {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(
                        text = if (internetRequested) "Requested" else "Not requested",
                        style = MaterialTheme.typography.titleMedium
                    )
                    Text(
                        text = "This is read from the app's declared permissions.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }

            SectionHeader("Declared permissions (${permissions.size})")
            PremiumCard {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    if (permissions.isEmpty()) {
                        Text("None", style = MaterialTheme.typography.bodyMedium)
                    } else {
                        permissions.forEach { permission ->
                            Text(
                                text = permission.substringAfterLast('.'),
                                style = MaterialTheme.typography.bodyMedium
                            )
                        }
                    }
                }
            }

            SectionHeader("App lock")
            PremiumCard {
                Text(
                    text = "App PIN, biometric lock and data deletion controls are not " +
                        "available in this version yet.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(16.dp)
                )
            }
        }
    }
}
EOF

w $B/features/settings/SettingsScreen.kt <<'EOF'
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
EOF

w $B/features/about/AboutScreen.kt <<'EOF'
package `in`.hariom.callguard.features.about

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold

@Composable
fun AboutScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val versionName = remember {
        runCatching { context.packageManager.getPackageInfo(context.packageName, 0).versionName }
            .getOrNull() ?: "Unknown"
    }

    ScreenScaffold(title = "About", onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(96.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.primaryContainer),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Filled.Shield,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.size(48.dp)
                )
            }
            Text("HCC CALLGUARD", style = MaterialTheme.typography.headlineMedium)
            Text(
                text = "Offline-first call protection",
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )

            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    InfoLine("Version", versionName)
                    InfoLine("Package", context.packageName)
                    InfoLine("Minimum Android", "10 (API 29)")
                }
            }
        }
    }
}

@Composable
private fun InfoLine(label: String, value: String) {
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Text(text = value, style = MaterialTheme.typography.titleMedium)
    }
}
EOF

# ---------------------------------------------------------------- navigation
w $B/navigation/Routes.kt <<'EOF'
package `in`.hariom.callguard.navigation

object Routes {
    const val SPLASH = "splash"
    const val ONBOARDING = "onboarding"

    // Bottom navigation tabs
    const val DASHBOARD = "dashboard"
    const val PROTECTION = "protection"
    const val HISTORY = "history"
    const val ANALYTICS = "analytics"
    const val SETTINGS = "settings"

    // Secondary screens
    const val WHITELIST = "whitelist"
    const val BLACKLIST = "blacklist"
    const val FIREWALL = "firewall"
    const val AUTOMATION = "automation"
    const val BACKUP = "backup"
    const val PRIVACY = "privacy"
    const val ABOUT = "about"
}
EOF

w $B/navigation/BottomDestinations.kt <<'EOF'
package `in`.hariom.callguard.navigation

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Shield
import androidx.compose.ui.graphics.vector.ImageVector

data class BottomDestination(
    val route: String,
    val label: String,
    val icon: ImageVector
)

object BottomDestinations {
    val items: List<BottomDestination> = listOf(
        BottomDestination(Routes.DASHBOARD, "Home", Icons.Filled.Home),
        BottomDestination(Routes.PROTECTION, "Protection", Icons.Filled.Shield),
        BottomDestination(Routes.HISTORY, "History", Icons.Filled.History),
        BottomDestination(Routes.ANALYTICS, "Analytics", Icons.Filled.BarChart),
        BottomDestination(Routes.SETTINGS, "Settings", Icons.Filled.Settings)
    )

    val routes: Set<String> = items.map { it.route }.toSet()
}
EOF

w $B/navigation/AppNavHost.kt <<'EOF'
package `in`.hariom.callguard.navigation

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import `in`.hariom.callguard.features.about.AboutScreen
import `in`.hariom.callguard.features.analytics.AnalyticsScreen
import `in`.hariom.callguard.features.automation.AutomationScreen
import `in`.hariom.callguard.features.backup.BackupRestoreScreen
import `in`.hariom.callguard.features.blacklist.BlacklistScreen
import `in`.hariom.callguard.features.dashboard.DashboardScreen
import `in`.hariom.callguard.features.firewall.FirewallScreen
import `in`.hariom.callguard.features.history.HistoryScreen
import `in`.hariom.callguard.features.onboarding.OnboardingScreen
import `in`.hariom.callguard.features.privacy.PrivacySecurityScreen
import `in`.hariom.callguard.features.protection.ProtectionScreen
import `in`.hariom.callguard.features.settings.SettingsScreen
import `in`.hariom.callguard.features.splash.SplashScreen
import `in`.hariom.callguard.features.whitelist.WhitelistScreen

@Composable
fun AppNavHost(navController: NavHostController = rememberNavController()) {
    val backStackEntry by navController.currentBackStackEntryAsState()
    val currentRoute = backStackEntry?.destination?.route
    val showBottomBar = currentRoute != null && currentRoute in BottomDestinations.routes

    val openScreen: (String) -> Unit = { route ->
        navController.navigate(route) { launchSingleTop = true }
    }
    val openTab: (String) -> Unit = { route -> navController.navigateToTab(route) }
    val goBack: () -> Unit = { navController.popBackStack() }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        bottomBar = {
            AnimatedVisibility(
                visible = showBottomBar,
                enter = slideInVertically(initialOffsetY = { it }) + fadeIn(),
                exit = slideOutVertically(targetOffsetY = { it }) + fadeOut()
            ) {
                AppBottomBar(currentRoute = currentRoute, onSelect = openTab)
            }
        }
    ) { innerPadding ->
        NavHost(
            navController = navController,
            startDestination = Routes.SPLASH,
            modifier = Modifier.padding(innerPadding),
            enterTransition = { fadeIn(tween(220)) },
            exitTransition = { fadeOut(tween(160)) },
            popEnterTransition = { fadeIn(tween(220)) },
            popExitTransition = { fadeOut(tween(160)) }
        ) {
            composable(Routes.SPLASH) {
                SplashScreen(
                    onFinished = { onboardingCompleted ->
                        val next = if (onboardingCompleted) Routes.DASHBOARD else Routes.ONBOARDING
                        navController.navigate(next) {
                            popUpTo(Routes.SPLASH) { inclusive = true }
                        }
                    }
                )
            }
            composable(Routes.ONBOARDING) {
                OnboardingScreen(
                    onFinished = {
                        navController.navigate(Routes.DASHBOARD) {
                            popUpTo(Routes.ONBOARDING) { inclusive = true }
                        }
                    }
                )
            }

            composable(Routes.DASHBOARD) {
                DashboardScreen(onOpenScreen = openScreen, onOpenTab = openTab)
            }
            composable(Routes.PROTECTION) { ProtectionScreen(onOpenScreen = openScreen) }
            composable(Routes.HISTORY) { HistoryScreen() }
            composable(Routes.ANALYTICS) { AnalyticsScreen() }
            composable(Routes.SETTINGS) { SettingsScreen(onOpenScreen = openScreen) }

            composable(Routes.WHITELIST) { WhitelistScreen(onBack = goBack) }
            composable(Routes.BLACKLIST) { BlacklistScreen(onBack = goBack) }
            composable(Routes.FIREWALL) { FirewallScreen(onBack = goBack) }
            composable(Routes.AUTOMATION) { AutomationScreen(onBack = goBack) }
            composable(Routes.BACKUP) { BackupRestoreScreen(onBack = goBack) }
            composable(Routes.PRIVACY) { PrivacySecurityScreen(onBack = goBack) }
            composable(Routes.ABOUT) { AboutScreen(onBack = goBack) }
        }
    }
}

/** Tab switching keeps each tab's state and never stacks duplicate destinations. */
private fun NavHostController.navigateToTab(route: String) {
    navigate(route) {
        popUpTo(Routes.DASHBOARD) { saveState = true }
        launchSingleTop = true
        restoreState = true
    }
}

@Composable
private fun AppBottomBar(currentRoute: String?, onSelect: (String) -> Unit) {
    NavigationBar(containerColor = MaterialTheme.colorScheme.surface) {
        BottomDestinations.items.forEach { destination ->
            NavigationBarItem(
                selected = currentRoute == destination.route,
                onClick = { onSelect(destination.route) },
                icon = { Icon(imageVector = destination.icon, contentDescription = null) },
                label = { Text(destination.label) }
            )
        }
    }
}
EOF

w $B/MainActivity.kt <<'EOF'
package `in`.hariom.callguard

import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dagger.hilt.android.AndroidEntryPoint
import `in`.hariom.callguard.navigation.AppNavHost
import `in`.hariom.callguard.ui.MainViewModel
import `in`.hariom.callguard.ui.theme.CallGuardTheme
import `in`.hariom.callguard.ui.theme.useDarkTheme

@AndroidEntryPoint
class MainActivity : ComponentActivity() {

    private val viewModel: MainViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            val themeMode by viewModel.themeMode.collectAsStateWithLifecycle()
            val accent by viewModel.accentColor.collectAsStateWithLifecycle()
            val darkTheme = themeMode.useDarkTheme()

            DisposableEffect(darkTheme) {
                enableEdgeToEdge(
                    statusBarStyle = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { darkTheme },
                    navigationBarStyle = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { darkTheme }
                )
                onDispose { }
            }

            CallGuardTheme(themeMode = themeMode, accent = accent) {
                AppNavHost()
            }
        }
    }
}
EOF

# ---------------------------------------------------------------- tests
w $T/domain/model/AccentColorTest.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class AccentColorTest {

    @Test
    fun fromName_returnsMatchingAccent() {
        assertEquals(AccentColor.PURPLE, AccentColor.fromName("PURPLE"))
        assertEquals(AccentColor.TEAL, AccentColor.fromName("TEAL"))
    }

    @Test
    fun fromName_invalidFallsBackToBlue() {
        assertEquals(AccentColor.BLUE, AccentColor.fromName(null))
        assertEquals(AccentColor.BLUE, AccentColor.fromName("PINK"))
    }
}
EOF

w $T/domain/model/ProtectionModeTest.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ProtectionModeTest {

    @Test
    fun fromName_returnsMatchingMode() {
        assertEquals(ProtectionMode.STRICT, ProtectionMode.fromName("STRICT"))
        assertEquals(ProtectionMode.SMART, ProtectionMode.fromName("SMART"))
    }

    @Test
    fun fromName_invalidFallsBackToSmart() {
        assertEquals(ProtectionMode.SMART, ProtectionMode.fromName(null))
        assertEquals(ProtectionMode.SMART, ProtectionMode.fromName("strict"))
    }
}
EOF

w $T/domain/model/StrictModePolicyTest.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StrictModePolicyTest {

    @Test
    fun enablingProtectionInStrictMode_needsWarning() {
        assertTrue(
            StrictModePolicy.becomesActive(
                wasEnabled = false, wasMode = ProtectionMode.STRICT,
                nowEnabled = true, nowMode = ProtectionMode.STRICT
            )
        )
    }

    @Test
    fun switchingToStrictWhileEnabled_needsWarning() {
        assertTrue(
            StrictModePolicy.becomesActive(
                wasEnabled = true, wasMode = ProtectionMode.SMART,
                nowEnabled = true, nowMode = ProtectionMode.STRICT
            )
        )
    }

    @Test
    fun switchingToStrictWhileDisabled_needsNoWarningYet() {
        assertFalse(
            StrictModePolicy.becomesActive(
                wasEnabled = false, wasMode = ProtectionMode.SMART,
                nowEnabled = false, nowMode = ProtectionMode.STRICT
            )
        )
    }

    @Test
    fun alreadyStrictAndActive_needsNoWarning() {
        assertFalse(
            StrictModePolicy.becomesActive(
                wasEnabled = true, wasMode = ProtectionMode.STRICT,
                nowEnabled = true, nowMode = ProtectionMode.STRICT
            )
        )
    }

    @Test
    fun turningProtectionOffOrUsingSmart_needsNoWarning() {
        assertFalse(
            StrictModePolicy.becomesActive(
                wasEnabled = true, wasMode = ProtectionMode.STRICT,
                nowEnabled = false, nowMode = ProtectionMode.STRICT
            )
        )
        assertFalse(
            StrictModePolicy.becomesActive(
                wasEnabled = false, wasMode = ProtectionMode.SMART,
                nowEnabled = true, nowMode = ProtectionMode.SMART
            )
        )
    }
}
EOF

# ---------------------------------------------------------------- docs
w README.md <<'EOF'
# HCC CALLGUARD

Premium, offline-first Android call-blocking app.

- Package: `in.hariom.callguard`
- Min SDK 29, target SDK 35
- Kotlin, Jetpack Compose, Material 3
- MVVM + Clean Architecture, Hilt, Room, DataStore, WorkManager, Navigation Compose

## Status

**Phase 1: premium UI and navigation.** All 14 screens exist, with bottom navigation,
Dark / Light / System themes and a selectable accent color.

**Call blocking is not implemented yet.** The protection switch and mode (Strict / Smart)
are saved as preferences, but no calls are screened or blocked. Whitelist, blacklist,
firewall, automation, history, analytics and backup screens show empty states until
their phases are built.

No internet permission is declared. Library components (for example WorkManager) add a
few standard permissions; the Privacy & Security screen lists the real declared set.

## Structure

```
app/src/main/java/in/hariom/callguard/
  core/         DI modules
  data/         repository implementations (DataStore)
  domain/       models, policies, repository interfaces
  database/     Room database, entities, DAOs
  navigation/   routes, bottom destinations, NavHost
  ui/           theme and shared components
  features/     one package per screen
  service/ permissions/ security/ workers/   reserved for later phases
```

## Build

Debug APK through GitHub Actions: push to `main`, then download the
`hcc-callguard-debug-apk` artifact from the workflow run.

Local build (needs JDK 17 and the Android SDK):

```
./gradlew testDebugUnitTest assembleDebug
```

## Privacy

No analytics and no contact or call data leaves the device.
No signing keys are stored in this repository.
EOF

w CHANGELOG.md <<'EOF'
# Changelog

All notable changes are documented here. Format based on Keep a Changelog.

## [0.2.0] - Phase 1

### Added
- 14 screens: Splash, Onboarding, Dashboard, Protection, Blocked History, Whitelist,
  Blacklist, Firewall, Automation, Analytics, Backup & Restore, Privacy & Security,
  Settings, About.
- Bottom navigation with state preservation and proper back navigation.
- Animated protection switch, Strict mode confirmation dialog.
- Accent color selection (Blue, Purple, Teal) and persisted theme.
- Persisted onboarding, protection switch and protection mode preferences.
- Privacy screen that reads the app's real declared permissions.
- Unit tests for accent, protection mode and Strict-mode warning policy.

### Changed
- Phase 0 placeholder home screen replaced by the real dashboard.

### Not included
- Call blocking, permissions and call screening (later phases).

## [0.1.0] - Phase 0

### Added
- Android project foundation (Kotlin, Compose, Material 3, Gradle Kotlin DSL, min SDK 29).
- Hilt, Room (schema v1), DataStore, WorkManager and Navigation Compose foundations.
- Dark / Light / System theme foundation with a persisted selection.
- R8/ProGuard baseline rules (R8 disabled until Phase 14).
- GitHub Actions debug APK workflow.
EOF

echo
echo "Phase 1 files created. Next: commit, push and watch the build."
