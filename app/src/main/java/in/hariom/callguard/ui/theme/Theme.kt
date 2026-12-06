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
