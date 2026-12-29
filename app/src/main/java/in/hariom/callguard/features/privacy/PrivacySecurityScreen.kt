@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.privacy

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.security.AutoLockOptions
import `in`.hariom.callguard.permissions.SettingsIntents
import `in`.hariom.callguard.permissions.startSettingsIntent
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import `in`.hariom.callguard.ui.components.findActivity
import `in`.hariom.callguard.ui.theme.StatusAmber
import `in`.hariom.callguard.ui.theme.StatusGreen
import java.time.LocalDate
import kotlinx.coroutines.launch

private enum class PinAction { ENABLE, CHANGE, DISABLE }

private fun toast(context: Context, text: String) =
    Toast.makeText(context, text, Toast.LENGTH_LONG).show()

@Composable
fun PrivacySecurityScreen(
    onBack: () -> Unit,
    onOpenSetup: () -> Unit = {},
    securityViewModel: SecurityViewModel = hiltViewModel(),
    permissionViewModel: PermissionStatusViewModel = hiltViewModel(),
    dataViewModel: DataViewModel = hiltViewModel()
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val settings by securityViewModel.settings.collectAsStateWithLifecycle()
    val permissionItems by permissionViewModel.items.collectAsStateWithLifecycle()
    val counts by dataViewModel.counts.collectAsStateWithLifecycle()

    var pinAction by remember { mutableStateOf<PinAction?>(null) }
    var confirmHistory by remember { mutableStateOf(false) }
    var confirmDeleteAll by remember { mutableStateOf(false) }
    var typedConfirmation by remember { mutableStateOf("") }

    OnActivityResume { permissionViewModel.refresh() }

    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                toast(context, if (dataViewModel.exportTo(uri)) "Your data was exported" else "The export failed")
            }
        }
    }

    val declaredPermissions = remember {
        runCatching {
            context.packageManager
                .getPackageInfo(context.packageName, PackageManager.GET_PERMISSIONS)
                .requestedPermissions
                ?.toList()
        }.getOrNull().orEmpty()
    }

    ScreenScaffold(title = "Privacy & Security", onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // ---------------------------------------------------------------- app lock
            SectionHeader("App lock")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    SwitchRow(
                        title = "Lock the app with a PIN",
                        description = "Asks for your PIN when you open the app. Call blocking " +
                            "keeps working while it is locked.",
                        checked = settings.lockEnabled,
                        onChange = { turnOn ->
                            pinAction = if (turnOn) PinAction.ENABLE else PinAction.DISABLE
                        }
                    )
                    if (settings.lockEnabled) {
                        if (securityViewModel.biometricAvailable()) {
                            SwitchRow(
                                title = "Unlock with fingerprint or face",
                                description = "Uses Android's secure biometric prompt. Your PIN " +
                                    "always works as a fallback.",
                                checked = settings.biometricEnabled,
                                onChange = { turnOn ->
                                    if (turnOn) {
                                        securityViewModel.authenticateBiometric(context) {
                                            securityViewModel.setBiometricEnabled(true)
                                        }
                                    } else {
                                        securityViewModel.setBiometricEnabled(false)
                                    }
                                }
                            )
                        }
                        Text("Lock after leaving the app", style = MaterialTheme.typography.titleMedium)
                        Row(
                            modifier = Modifier.horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            AutoLockOptions.OPTIONS.forEach { (seconds, label) ->
                                FilterChip(
                                    selected = settings.autoLockSeconds == seconds,
                                    onClick = { securityViewModel.setAutoLock(seconds) },
                                    label = { Text(label) }
                                )
                            }
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            OutlinedButton(onClick = { pinAction = PinAction.CHANGE }) { Text("Change PIN") }
                            OutlinedButton(onClick = { securityViewModel.lockNow() }) { Text("Lock now") }
                        }
                    }
                    Text(
                        text = "Your PIN is never stored. Only a salted, slow hash is kept, " +
                            "tied to a key that cannot leave this phone. If you forget it, the " +
                            "only way back in is to clear this app's data in Android settings.",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }

            SectionHeader("Screen privacy")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(16.dp)) {
                    SwitchRow(
                        title = "Hide the app in recent apps",
                        description = "Blanks the app's preview and blocks screenshots and screen recording.",
                        checked = settings.hideInRecents,
                        onChange = securityViewModel::setHideInRecents
                    )
                }
            }

            // ---------------------------------------------------------------- permissions
            SectionHeader("Permission status")
            permissionItems.forEach { item ->
                PremiumCard(
                    modifier = Modifier.fillMaxWidth(),
                    containerColor = if (item.granted) {
                        MaterialTheme.colorScheme.surface
                    } else {
                        StatusAmber.copy(alpha = 0.12f)
                    }
                ) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Icon(
                                imageVector = if (item.granted) Icons.Filled.CheckCircle else Icons.Filled.Warning,
                                contentDescription = null,
                                tint = if (item.granted) StatusGreen else StatusAmber
                            )
                            Text(
                                text = item.title + if (item.granted) ": allowed" else ": not allowed",
                                style = MaterialTheme.typography.titleMedium
                            )
                        }
                        Text(
                            text = item.purpose,
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        OutlinedButton(
                            onClick = {
                                openPermissionSettings(context, item.id, permissionViewModel, onOpenSetup)
                            }
                        ) { Text(if (item.granted) "Open settings" else "Fix this") }
                    }
                }
            }

            // ---------------------------------------------------------------- data
            SectionHeader("Your data on this device")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Text("Whitelist: ${counts.whitelist}")
                    Text("Blacklist: ${counts.blacklist}")
                    Text("Firewall rules: ${counts.firewallRules}")
                    Text("Schedules: ${counts.schedules}")
                    Text("Profiles: ${counts.profiles}")
                    Text("Blocked call history: ${counts.history}")
                    Button(
                        onClick = {
                            exportLauncher.launch("hcc-callguard-my-data-${LocalDate.now()}.json")
                        },
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 8.dp)
                    ) { Text("Export all my data") }
                    OutlinedButton(
                        onClick = { confirmHistory = true },
                        enabled = counts.history > 0,
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("Delete call history") }
                    OutlinedButton(
                        onClick = {
                            typedConfirmation = ""
                            confirmDeleteAll = true
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("Delete everything") }
                }
            }

            // ---------------------------------------------------------------- facts
            SectionHeader("Privacy facts")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Fact("Everything stays on this phone. There is no account, no cloud and no analytics.")
                    Fact("Contacts and call numbers are never uploaded. Calls are checked on the device.")
                    Fact("The internet is used only when you tap Check for updates, and it contacts github.com only.")
                    Fact("The app does not read your call log or the text of any message.")
                    Fact("The database is not encrypted. It is protected by Android's app sandbox, " +
                        "and backups and exports are plain text files that you choose where to save.")
                }
            }

            SectionHeader("Declared permissions (${declaredPermissions.size})")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    declaredPermissions.forEach {
                        Text(it.substringAfterLast('.'), style = MaterialTheme.typography.bodyMedium)
                    }
                }
            }
        }
    }

    // -------------------------------------------------------------------- dialogs
    when (pinAction) {
        PinAction.ENABLE -> PinDialog(
            title = "Set a PIN",
            fieldLabels = listOf("New PIN", "Repeat PIN"),
            confirmLabel = "Turn on",
            hint = securityViewModel.pinRulesHint + " Avoid repeated digits and straight runs like 1234.",
            onSubmit = { values -> securityViewModel.enableLock(values[0], values[1]) },
            onDismiss = { pinAction = null }
        )

        PinAction.CHANGE -> PinDialog(
            title = "Change PIN",
            fieldLabels = listOf("Current PIN", "New PIN", "Repeat new PIN"),
            confirmLabel = "Change",
            hint = securityViewModel.pinRulesHint,
            onSubmit = { values -> securityViewModel.changePin(values[0], values[1], values[2]) },
            onDismiss = { pinAction = null }
        )

        PinAction.DISABLE -> PinDialog(
            title = "Turn off app lock",
            fieldLabels = listOf("Current PIN"),
            confirmLabel = "Turn off",
            onSubmit = { values -> securityViewModel.disableLock(values[0]) },
            onDismiss = { pinAction = null }
        )

        null -> Unit
    }

    if (confirmHistory) {
        AlertDialog(
            onDismissRequest = { confirmHistory = false },
            title = { Text("Delete call history?") },
            text = { Text("All ${counts.history} blocked call records are deleted from this device. Your lists and rules are kept.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        confirmHistory = false
                        scope.launch {
                            dataViewModel.clearHistory()
                            toast(context, "Call history deleted")
                        }
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { confirmHistory = false }) { Text("Cancel") } }
        )
    }

    if (confirmDeleteAll) {
        AlertDialog(
            onDismissRequest = { confirmDeleteAll = false },
            title = { Text("Delete everything?") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(
                        "This deletes your whitelist, blacklist, firewall rules, schedules, " +
                            "profiles, call history, all settings and the app PIN. The app " +
                            "closes and starts like new. This cannot be undone. Export your " +
                            "data first if you may need it."
                    )
                    OutlinedTextField(
                        value = typedConfirmation,
                        onValueChange = { typedConfirmation = it },
                        label = { Text("Type DELETE to confirm") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Text),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            },
            confirmButton = {
                TextButton(
                    enabled = typedConfirmation.trim() == "DELETE",
                    onClick = {
                        confirmDeleteAll = false
                        scope.launch {
                            dataViewModel.deleteEverything()
                            toast(context, "Everything was deleted. Open the app again to start over.")
                            context.findActivity()?.finishAffinity()
                        }
                    }
                ) { Text("Delete everything") }
            },
            dismissButton = { TextButton(onClick = { confirmDeleteAll = false }) { Text("Cancel") } }
        )
    }
}

private fun openPermissionSettings(
    context: Context,
    id: PermissionId,
    viewModel: PermissionStatusViewModel,
    onOpenSetup: () -> Unit
) {
    val appDetails = SettingsIntents.appDetails(context)
    when (id) {
        PermissionId.CONTACTS -> context.startSettingsIntent(appDetails)
        PermissionId.CALL_SCREENING -> onOpenSetup()
        PermissionId.NOTIFICATION_ACCESS ->
            context.startSettingsIntent(SettingsIntents.notificationListenerSettings(), appDetails)
        PermissionId.NOTIFICATIONS -> context.startSettingsIntent(
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
            appDetails
        )
        PermissionId.INSTALL_UPDATES -> context.startSettingsIntent(viewModel.unknownSourcesIntent(), appDetails)
    }
}

@Composable
private fun SwitchRow(
    title: String,
    description: String,
    checked: Boolean,
    onChange: (Boolean) -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .toggleable(value = checked, role = Role.Switch, onValueChange = onChange),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, style = MaterialTheme.typography.titleMedium)
            Text(
                text = description,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        Switch(checked = checked, onCheckedChange = null)
    }
}

@Composable
private fun Fact(text: String) {
    Text(text = text, style = MaterialTheme.typography.bodyMedium)
}
