package `in`.hariom.callguard

import android.graphics.Color
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.lifecycleScope
import dagger.hilt.android.AndroidEntryPoint
import `in`.hariom.callguard.features.lock.AppLockGate
import `in`.hariom.callguard.navigation.AppNavHost
import `in`.hariom.callguard.navigation.Routes
import `in`.hariom.callguard.security.AppLockController
import `in`.hariom.callguard.ui.MainViewModel
import `in`.hariom.callguard.ui.theme.CallGuardTheme
import `in`.hariom.callguard.ui.theme.useDarkTheme
import javax.inject.Inject
import kotlinx.coroutines.launch

@AndroidEntryPoint
class MainActivity : ComponentActivity() {

    private val viewModel: MainViewModel by viewModels()

    @Inject
    lateinit var appLock: AppLockController

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // "Hide the app in recent apps": also blocks screenshots and screen recording.
        lifecycleScope.launch {
            appLock.settings.collect { settings ->
                if (settings?.hideInRecents == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
            }
        }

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
                AppLockGate(controller = appLock) { resumeAtHome ->
                    AppNavHost(
                        startRoute = if (resumeAtHome) Routes.DASHBOARD else Routes.SPLASH
                    )
                }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        appLock.onForeground(System.currentTimeMillis())
    }

    override fun onStop() {
        // Turning the phone must not count as leaving the app.
        if (!isChangingConfigurations) appLock.onBackground(System.currentTimeMillis())
        super.onStop()
    }
}
