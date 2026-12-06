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
