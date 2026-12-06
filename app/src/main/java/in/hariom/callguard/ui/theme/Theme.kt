package `in`.hariom.callguard.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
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

@Composable
fun ThemeMode.useDarkTheme(): Boolean = when (this) {
    ThemeMode.SYSTEM -> isSystemInDarkTheme()
    ThemeMode.DARK -> true
    ThemeMode.LIGHT -> false
}

@Composable
fun CallGuardTheme(
    themeMode: ThemeMode = ThemeMode.SYSTEM,
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = if (themeMode.useDarkTheme()) DarkColors else LightColors,
        typography = CallGuardTypography,
        content = content
    )
}
