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
                        text = "HCC CALLGUARD stores your app preferences, your trusted and " +
                            "blocked numbers, and a list of calls it blocked. All of this stays " +
                            "on this device and is never uploaded. If you turn on WhatsApp management, only the " +
                            "sender and type of WhatsApp notifications are read, never the message text.",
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
                        text = "Internet is used only when you check for or download an app update, " +
                            "never to screen calls.",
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
