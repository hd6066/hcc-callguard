package `in`.hariom.callguard.features.whatsapp

import android.os.Build
import android.text.format.DateUtils
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.permissions.SettingsIntents
import `in`.hariom.callguard.permissions.startSettingsIntent
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import `in`.hariom.callguard.ui.theme.StatusAmber

@Composable
fun WhatsAppScreen(
    onBack: () -> Unit,
    viewModel: WhatsAppViewModel = hiltViewModel()
) {
    val settings by viewModel.settings.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var accessGranted by remember { mutableStateOf(viewModel.accessEnabled()) }
    OnActivityResume { accessGranted = viewModel.accessEnabled() }

    var keywords by remember(settings.declineKeywords) { mutableStateOf(settings.declineKeywords) }
    var keywordsError by remember { mutableStateOf<String?>(null) }

    ScreenScaffold(title = "WhatsApp", onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text("What this can and cannot do", style = MaterialTheme.typography.titleMedium)
                    Text(
                        text = "WhatsApp messages and calls do not pass through Android's call " +
                            "screening, so they cannot be blocked. With Notification access, " +
                            "HCC CALLGUARD can hide the notification of a message from an unknown " +
                            "sender, and try to press WhatsApp's own Decline button on a call. " +
                            "The message still arrives in WhatsApp, a notification sound may " +
                            "play for a moment, and Decline can stop working after a WhatsApp " +
                            "update.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Text(
                        text = "Only senders shown as a phone number are handled, using your " +
                            "protection mode, whitelist, blacklist and firewall rules. Senders " +
                            "shown as a name, group chats and ongoing calls are never touched. " +
                            "For a more reliable option, also use WhatsApp's own setting: " +
                            "Privacy, Calls, Silence unknown callers.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }

            SectionHeader("Notification access")
            PremiumCard(
                modifier = Modifier.fillMaxWidth(),
                containerColor = if (accessGranted) {
                    MaterialTheme.colorScheme.surface
                } else {
                    StatusAmber.copy(alpha = 0.15f)
                },
                borderColor = if (accessGranted) {
                    MaterialTheme.colorScheme.outline.copy(alpha = 0.25f)
                } else {
                    StatusAmber.copy(alpha = 0.6f)
                }
            ) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Text(
                        text = if (accessGranted) "Allowed" else "Not allowed yet",
                        style = MaterialTheme.typography.titleMedium
                    )
                    Text(
                        text = "Android lets an app read notifications only after you turn this " +
                            "on. HCC CALLGUARD looks only at WhatsApp and WhatsApp Business " +
                            "notifications, reads the sender and type but never the message " +
                            "text, and stores nothing except counters.",
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Button(
                        onClick = {
                            context.startSettingsIntent(
                                SettingsIntents.notificationListenerSettings(),
                                SettingsIntents.appDetails(context)
                            )
                        }
                    ) { Text(if (accessGranted) "Open notification access" else "Allow notification access") }
                    if (!accessGranted && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        Text(
                            text = "If the switch is greyed out, Android is blocking it because " +
                                "this app was installed from outside the Play Store. Open App " +
                                "info, tap the three dots at the top right, choose Allow " +
                                "restricted settings, then try again.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        OutlinedButton(
                            onClick = {
                                context.startSettingsIntent(SettingsIntents.appDetails(context))
                            }
                        ) { Text("Open App info") }
                    }
                }
            }

            SectionHeader("WhatsApp management")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    OptionSwitch(
                        title = "Manage WhatsApp",
                        description = "Off by default. Works only while protection is ON and " +
                            "notification access is allowed.",
                        checked = settings.enabled,
                        onChange = viewModel::setEnabled
                    )
                    OptionSwitch(
                        title = "Hide messages from unknown senders",
                        description = "Removes the notification. The message stays in WhatsApp.",
                        checked = settings.hideMessages,
                        onChange = viewModel::setHideMessages
                    )
                    OptionSwitch(
                        title = "Decline calls from unknown senders",
                        description = "Presses WhatsApp's Decline button when a call rings.",
                        checked = settings.declineCalls,
                        onChange = viewModel::setDeclineCalls
                    )
                    if (settings.enabled && !accessGranted) {
                        Text(
                            text = "Notification access is off, so nothing happens yet.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.error
                        )
                    }
                }
            }

            SectionHeader("Decline button words")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Text(
                        text = "The button is found by its label. If your phone is in another " +
                            "language, add the word on WhatsApp's red button, separated by commas.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    OutlinedTextField(
                        value = keywords,
                        onValueChange = {
                            keywords = it
                            keywordsError = null
                        },
                        label = { Text("Words") },
                        singleLine = true,
                        isError = keywordsError != null,
                        supportingText = keywordsError?.let { message -> { Text(message) } },
                        modifier = Modifier.fillMaxWidth()
                    )
                    OutlinedButton(
                        onClick = {
                            if (!viewModel.saveKeywords(keywords)) {
                                keywordsError = "Enter at least one word."
                            }
                        }
                    ) { Text("Save words") }
                }
            }

            SectionHeader("Activity")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Text("Notifications hidden: ${settings.hiddenCount}")
                    Text("Decline button pressed: ${settings.declinedCount}")
                    Text("Calls where no Decline button was found: ${settings.declineMissingCount}")
                    val lastEvent = if (settings.lastEvent.isBlank()) {
                        "No WhatsApp notification seen yet."
                    } else {
                        val time = DateUtils.formatDateTime(
                            context,
                            settings.lastEventMillis,
                            DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_TIME or
                                DateUtils.FORMAT_ABBREV_MONTH
                        )
                        "Last: ${settings.lastEvent} ($time)"
                    }
                    Text(
                        text = lastEvent,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
    }
}

@Composable
private fun OptionSwitch(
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
