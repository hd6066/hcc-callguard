package `in`.hariom.callguard.features.lock

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.security.AppLockController

/**
 * Shows the app only when the lock is off or has been opened. While locked, none of the app's
 * screens are composed at all, so nothing sensitive is on the screen or in the accessibility tree.
 * [content] receives true when the screens were shown before in this session (after an unlock), so
 * the splash screen can be skipped.
 */
@Composable
fun AppLockGate(
    controller: AppLockController,
    content: @Composable (resumeAtHome: Boolean) -> Unit
) {
    val settings by controller.settings.collectAsStateWithLifecycle()
    val unlocked by controller.unlocked.collectAsStateWithLifecycle()
    val current = settings

    when {
        current == null -> Box(
            modifier = Modifier
                .fillMaxSize()
                .background(MaterialTheme.colorScheme.background)
        )

        !current.lockEnabled || unlocked -> {
            val resumeAtHome = remember { controller.hasShownContent }
            SideEffect { controller.hasShownContent = true }
            content(resumeAtHome)
        }

        else -> LockScreen(controller = controller, biometricEnabled = current.biometricEnabled)
    }
}
