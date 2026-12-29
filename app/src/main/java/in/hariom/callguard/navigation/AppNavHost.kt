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
import `in`.hariom.callguard.features.setup.SetupWizardScreen
import `in`.hariom.callguard.features.splash.SplashScreen
import `in`.hariom.callguard.features.update.AppUpdateScreen
import `in`.hariom.callguard.features.whatsapp.WhatsAppScreen
import `in`.hariom.callguard.features.whitelist.WhitelistScreen

@Composable
fun AppNavHost(
    navController: NavHostController = rememberNavController(),
    startRoute: String = Routes.SPLASH
) {
    val backStackEntry by navController.currentBackStackEntryAsState()
    val currentRoute = backStackEntry?.destination?.route
    val showBottomBar = currentRoute != null && currentRoute in BottomDestinations.routes

    val openScreen: (String) -> Unit = { route ->
        navController.navigate(route) { launchSingleTop = true }
    }
    val openTab: (String) -> Unit = { route -> navController.navigateToTab(route) }
    val goBack: () -> Unit = { navController.popBackStack() }
    val openSetup: () -> Unit = {
        navController.navigate(Routes.SETUP) { launchSingleTop = true }
    }
    val exitSetup: () -> Unit = {
        navController.navigate(Routes.DASHBOARD) {
            popUpTo(Routes.SETUP) { inclusive = true }
            launchSingleTop = true
        }
    }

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
            startDestination = startRoute,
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
                        navController.navigate(Routes.SETUP) {
                            popUpTo(Routes.ONBOARDING) { inclusive = true }
                        }
                    }
                )
            }

            composable(Routes.SETUP) { SetupWizardScreen(onExit = exitSetup) }

            composable(Routes.DASHBOARD) {
                DashboardScreen(
                    onOpenScreen = openScreen,
                    onOpenTab = openTab,
                    onOpenSetup = openSetup
                )
            }
            composable(Routes.PROTECTION) {
                ProtectionScreen(onOpenScreen = openScreen, onOpenSetup = openSetup)
            }
            composable(Routes.HISTORY) { HistoryScreen() }
            composable(Routes.ANALYTICS) { AnalyticsScreen() }
            composable(Routes.SETTINGS) { SettingsScreen(onOpenScreen = openScreen) }

            composable(Routes.WHITELIST) { WhitelistScreen(onBack = goBack) }
            composable(Routes.BLACKLIST) { BlacklistScreen(onBack = goBack) }
            composable(Routes.FIREWALL) { FirewallScreen(onBack = goBack) }
            composable(Routes.AUTOMATION) { AutomationScreen(onBack = goBack) }
            composable(Routes.BACKUP) { BackupRestoreScreen(onBack = goBack) }
            composable(Routes.PRIVACY) {
                PrivacySecurityScreen(onBack = goBack, onOpenSetup = openSetup)
            }
            composable(Routes.ABOUT) { AboutScreen(onBack = goBack) }
            composable(Routes.UPDATE) { AppUpdateScreen(onBack = goBack) }
            composable(Routes.WHATSAPP) { WhatsAppScreen(onBack = goBack) }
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
