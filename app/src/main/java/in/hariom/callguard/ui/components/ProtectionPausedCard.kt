package `in`.hariom.callguard.ui.components

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import `in`.hariom.callguard.ui.theme.StatusAmber

/** Shown when Strict protection is ON but Contacts access is missing, so calls are allowed. */
@Composable
fun ProtectionPausedCard(onOpenSetup: () -> Unit, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    var notificationsAllowed by remember { mutableStateOf(notificationsGranted(context)) }
    val launcher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted -> notificationsAllowed = granted }

    PremiumCard(
        modifier = modifier,
        containerColor = StatusAmber.copy(alpha = 0.15f),
        borderColor = StatusAmber.copy(alpha = 0.6f)
    ) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Strict protection is paused", style = MaterialTheme.typography.titleMedium)
            Text(
                text = "Contacts access is off, so HCC CALLGUARD cannot tell saved contacts from " +
                    "unknown callers. To avoid blocking everyone, it is allowing calls until " +
                    "access is restored.",
                style = MaterialTheme.typography.bodyMedium
            )
            Button(onClick = onOpenSetup) { Text("Fix in setup") }
            if (!notificationsAllowed && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                OutlinedButton(
                    onClick = { launcher.launch(Manifest.permission.POST_NOTIFICATIONS) }
                ) { Text("Allow notifications") }
            }
        }
    }
}

private fun notificationsGranted(context: Context): Boolean =
    Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
        ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
        PackageManager.PERMISSION_GRANTED
