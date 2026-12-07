package `in`.hariom.callguard.features.setup

import android.Manifest
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Contacts
import androidx.compose.material.icons.filled.Error
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material.icons.filled.VerifiedUser
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.core.app.ActivityCompat
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.ContactsPermissionStatus
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionReadiness
import `in`.hariom.callguard.domain.model.ReadinessLevel
import `in`.hariom.callguard.domain.model.ScreeningRoleStatus
import `in`.hariom.callguard.features.protection.ProtectionUiState
import `in`.hariom.callguard.features.protection.ProtectionViewModel
import `in`.hariom.callguard.features.protection.description
import `in`.hariom.callguard.features.protection.label
import `in`.hariom.callguard.permissions.SettingsIntents
import `in`.hariom.callguard.permissions.startSettingsIntent
import `in`.hariom.callguard.ui.components.EngineNotice
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.StrictModeWarningDialog
import `in`.hariom.callguard.ui.components.findActivity
import `in`.hariom.callguard.ui.theme.StatusAmber
import `in`.hariom.callguard.ui.theme.StatusGreen
import `in`.hariom.callguard.ui.theme.StatusRed

private const val STEP_COUNT = 6
private const val STEP_CONTACTS = 2
private const val STEP_ROLE = 3

@Composable
fun SetupWizardScreen(
    onExit: () -> Unit,
    viewModel: SetupViewModel = hiltViewModel(),
    protectionViewModel: ProtectionViewModel = hiltViewModel()
) {
    val readiness by viewModel.readiness.collectAsStateWithLifecycle()
    val protection by protectionViewModel.uiState.collectAsStateWithLifecycle()
    var step by rememberSaveable { mutableStateOf(0) }
    var selectedMode by rememberSaveable { mutableStateOf(ProtectionMode.SMART) }

    val context = LocalContext.current
    val activity = context.findActivity()
    val shouldShowRationale = {
        activity != null &&
            ActivityCompat.shouldShowRequestPermissionRationale(
                activity,
                Manifest.permission.READ_CONTACTS
            )
    }

    // Picks up changes made in Android settings, including the role being removed.
    OnActivityResume { viewModel.refresh(shouldShowRationale()) }

    val contactsLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { viewModel.onContactsResult(shouldShowRationale()) }

    val roleLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { viewModel.refresh(shouldShowRationale()) }

    BackHandler(enabled = step > 0) { step -= 1 }

    ScreenScaffold(
        title = "Setup",
        onBack = {
            if (step > 0) {
                step -= 1
            } else {
                onExit()
            }
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 20.dp)
        ) {
            Text(
                text = "Step ${step + 1} of $STEP_COUNT",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            LinearProgressIndicator(
                progress = { (step + 1) / STEP_COUNT.toFloat() },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 8.dp)
            )

            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
                    .padding(vertical = 8.dp)
            ) {
                AnimatedContent(targetState = step, label = "setupStep") { current ->
                    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        when (current) {
                            0 -> InfoStep(
                                icon = Icons.Filled.Shield,
                                title = "Welcome to HCC CALLGUARD",
                                paragraphs = listOf(
                                    "This short setup connects HCC CALLGUARD to Android's " +
                                        "call screening system.",
                                    "Nothing is switched on until the last step, and you can " +
                                        "skip any step and come back to it later."
                                )
                            )

                            1 -> InfoStep(
                                icon = Icons.Filled.Phone,
                                title = "How call screening works",
                                paragraphs = listOf(
                                    "Android can ask a call screening app about an incoming call " +
                                        "before it rings. The app receives the caller's number, " +
                                        "decides, and tells Android to allow or reject the call.",
                                    "Some calls arrive without a number, for example hidden " +
                                        "caller ID. HCC CALLGUARD does not need your call log, " +
                                        "does not listen to calls and never uses the internet to decide about a call."
                                )
                            )

                            STEP_CONTACTS -> ContactsStep(
                                status = readiness.contacts,
                                onRequest = {
                                    contactsLauncher.launch(Manifest.permission.READ_CONTACTS)
                                },
                                onOpenSettings = {
                                    context.startSettingsIntent(SettingsIntents.appDetails(context))
                                }
                            )

                            STEP_ROLE -> RoleStep(
                                status = readiness.role,
                                onRequest = {
                                    val intent = viewModel.roleRequestIntent()
                                    if (intent != null) {
                                        roleLauncher.launch(intent)
                                    } else {
                                        viewModel.refresh(shouldShowRationale())
                                    }
                                },
                                onOpenDefaultApps = {
                                    context.startSettingsIntent(
                                        SettingsIntents.defaultApps(),
                                        SettingsIntents.appDetails(context)
                                    )
                                }
                            )

                            4 -> ReadinessStep(
                                readiness = readiness,
                                onRecheck = { viewModel.refresh(shouldShowRationale()) }
                            )

                            else -> EnableStep(
                                readiness = readiness,
                                protection = protection,
                                selectedMode = selectedMode,
                                onModeChange = { selectedMode = it },
                                onEnable = { protectionViewModel.setProtection(true, selectedMode) },
                                onGoToRole = { step = STEP_ROLE }
                            )
                        }
                    }
                }
            }

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 12.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                if (step > 0) {
                    OutlinedButton(
                        onClick = { step -= 1 },
                        modifier = Modifier.weight(1f)
                    ) { Text("Back") }
                }
                if (step < STEP_COUNT - 1) {
                    Button(
                        onClick = { step += 1 },
                        modifier = Modifier.weight(1f)
                    ) { Text("Next") }
                } else {
                    Button(
                        onClick = onExit,
                        modifier = Modifier.weight(1f)
                    ) { Text(if (protection.enabled) "Done" else "Finish later") }
                }
            }
        }
    }

    if (protection.pendingStrictWarning) {
        StrictModeWarningDialog(
            onConfirm = protectionViewModel::confirmPending,
            onDismiss = protectionViewModel::dismissPending
        )
    }
}

// ---------------------------------------------------------------- steps

@Composable
private fun InfoStep(icon: ImageVector, title: String, paragraphs: List<String>) {
    StepHeader(icon, title)
    paragraphs.forEach { BodyText(it) }
}

@Composable
private fun ContactsStep(
    status: ContactsPermissionStatus,
    onRequest: () -> Unit,
    onOpenSettings: () -> Unit
) {
    StepHeader(Icons.Filled.Contacts, "Contacts access")
    BodyText(
        "HCC CALLGUARD uses this permission only to check whether an incoming number is " +
            "saved in your contacts. Contacts are read on your device and are never uploaded."
    )
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            when (status) {
                ContactsPermissionStatus.GRANTED -> {
                    StatusPill("Allowed", StatusGreen)
                    BodyText("Contacts access is allowed.")
                }

                ContactsPermissionStatus.NOT_REQUESTED -> {
                    StatusPill("Not asked yet", StatusAmber)
                    BodyText("Android will ask you to confirm.")
                    Button(onClick = onRequest) { Text("Allow contacts access") }
                }

                ContactsPermissionStatus.DENIED -> {
                    StatusPill("Denied", StatusRed)
                    BodyText(
                        "Without Contacts access, Strict mode cannot tell saved contacts " +
                            "from unknown callers."
                    )
                    Button(onClick = onRequest) { Text("Try again") }
                }

                ContactsPermissionStatus.PERMANENTLY_DENIED -> {
                    StatusPill("Blocked in Android settings", StatusRed)
                    BodyText(
                        "Android will not show the permission dialog again. " +
                            "You can allow Contacts in the app settings."
                    )
                    Button(onClick = onOpenSettings) { Text("Open app settings") }
                }
            }
        }
    }
}

@Composable
private fun RoleStep(
    status: ScreeningRoleStatus,
    onRequest: () -> Unit,
    onOpenDefaultApps: () -> Unit
) {
    StepHeader(Icons.Filled.VerifiedUser, "Call screening app")
    BodyText(
        "Android lets only one app act as the call screening app. Choosing HCC CALLGUARD " +
            "is what allows it to screen incoming calls. Android shows its own confirmation, " +
            "and you can change this at any time in Android settings."
    )
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            when (status) {
                ScreeningRoleStatus.HELD -> {
                    StatusPill("Active", StatusGreen)
                    BodyText(
                        "HCC CALLGUARD is your call screening app. If you change this in " +
                            "Android settings, setup will show as incomplete."
                    )
                }

                ScreeningRoleStatus.NOT_HELD -> {
                    StatusPill("Not selected", StatusAmber)
                    BodyText("HCC CALLGUARD is not your call screening app yet.")
                    Button(onClick = onRequest) { Text("Set as call screening app") }
                    OutlinedButton(onClick = onOpenDefaultApps) {
                        Text("Open Android default apps")
                    }
                }

                ScreeningRoleStatus.UNAVAILABLE -> {
                    StatusPill("Not offered by this device", StatusRed)
                    BodyText(
                        "This device does not offer a call screening role, so HCC CALLGUARD " +
                            "cannot screen calls here."
                    )
                }
            }
        }
    }
}

@Composable
private fun ReadinessStep(readiness: ProtectionReadiness, onRecheck: () -> Unit) {
    StepHeader(Icons.Filled.CheckCircle, "Readiness check")
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            ChecklistRow(
                title = "Call screening app",
                detail = when (readiness.role) {
                    ScreeningRoleStatus.HELD -> "Active"
                    ScreeningRoleStatus.NOT_HELD -> "Not selected"
                    ScreeningRoleStatus.UNAVAILABLE -> "Not offered by this device"
                },
                state = if (readiness.role == ScreeningRoleStatus.HELD) {
                    ReadinessLevel.READY
                } else {
                    ReadinessLevel.NOT_READY
                }
            )
            ChecklistRow(
                title = "Contacts access",
                detail = when (readiness.contacts) {
                    ContactsPermissionStatus.GRANTED -> "Allowed"
                    ContactsPermissionStatus.NOT_REQUESTED -> "Not asked yet"
                    ContactsPermissionStatus.DENIED -> "Denied"
                    ContactsPermissionStatus.PERMANENTLY_DENIED -> "Blocked in Android settings"
                },
                state = if (readiness.contacts == ContactsPermissionStatus.GRANTED) {
                    ReadinessLevel.READY
                } else {
                    ReadinessLevel.ATTENTION
                }
            )
        }
    }
    BodyText(
        when (readiness.level) {
            ReadinessLevel.READY -> "Everything is in place."
            ReadinessLevel.ATTENTION ->
                "Calls can be screened, but Strict mode needs Contacts access to work properly."
            ReadinessLevel.NOT_READY ->
                "Android will not pass calls to HCC CALLGUARD until it is your call screening app."
        }
    )
    OutlinedButton(onClick = onRecheck) { Text("Check again") }
}

@Composable
private fun EnableStep(
    readiness: ProtectionReadiness,
    protection: ProtectionUiState,
    selectedMode: ProtectionMode,
    onModeChange: (ProtectionMode) -> Unit,
    onEnable: () -> Unit,
    onGoToRole: () -> Unit
) {
    StepHeader(Icons.Filled.Shield, "Enable protection")
    EngineNotice()

    when {
        protection.enabled -> {
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    StatusPill("Protection is ON", StatusGreen)
                    BodyText("Mode: ${protection.mode.label}. You can change this any time on the Protection screen.")
                }
            }
        }

        readiness.level == ReadinessLevel.NOT_READY -> {
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    BodyText(
                        "Protection cannot be enabled until HCC CALLGUARD is your call " +
                            "screening app."
                    )
                    Button(onClick = onGoToRole) { Text("Go to call screening step") }
                }
            }
        }

        else -> {
            BodyText("Choose how protection should work. You can change this later.")
            ProtectionMode.entries.forEach { mode ->
                ModeOption(
                    mode = mode,
                    selected = selectedMode == mode,
                    onSelect = { onModeChange(mode) }
                )
            }
            if (selectedMode == ProtectionMode.STRICT &&
                readiness.contacts != ContactsPermissionStatus.GRANTED
            ) {
                BodyText(
                    "Contacts access is missing, so Strict mode cannot recognise saved " +
                        "contacts yet."
                )
            }
            Button(onClick = onEnable, modifier = Modifier.fillMaxWidth()) {
                Text("Enable protection")
            }
        }
    }
}

// ---------------------------------------------------------------- small pieces

@Composable
private fun StepHeader(icon: ImageVector, title: String) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Box(
            modifier = Modifier
                .size(52.dp)
                .clip(CircleShape)
                .background(MaterialTheme.colorScheme.primaryContainer),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onPrimaryContainer
            )
        }
        Text(
            text = title,
            style = MaterialTheme.typography.titleLarge,
            modifier = Modifier.weight(1f)
        )
    }
}

@Composable
private fun BodyText(text: String) {
    Text(
        text = text,
        style = MaterialTheme.typography.bodyLarge,
        color = MaterialTheme.colorScheme.onSurfaceVariant
    )
}

@Composable
private fun StatusPill(text: String, color: Color) {
    Text(
        text = text,
        style = MaterialTheme.typography.labelLarge,
        color = MaterialTheme.colorScheme.onSurface,
        modifier = Modifier
            .clip(RoundedCornerShape(50))
            .background(color.copy(alpha = 0.25f))
            .padding(horizontal = 12.dp, vertical = 6.dp)
    )
}

@Composable
private fun ChecklistRow(title: String, detail: String, state: ReadinessLevel) {
    val icon = when (state) {
        ReadinessLevel.READY -> Icons.Filled.CheckCircle
        ReadinessLevel.ATTENTION -> Icons.Filled.Warning
        ReadinessLevel.NOT_READY -> Icons.Filled.Error
    }
    val tint = when (state) {
        ReadinessLevel.READY -> StatusGreen
        ReadinessLevel.ATTENTION -> StatusAmber
        ReadinessLevel.NOT_READY -> StatusRed
    }
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Icon(imageVector = icon, contentDescription = null, tint = tint)
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, style = MaterialTheme.typography.titleMedium)
            Text(
                text = detail,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
private fun ModeOption(mode: ProtectionMode, selected: Boolean, onSelect: () -> Unit) {
    PremiumCard(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .selectable(selected = selected, role = Role.RadioButton, onClick = onSelect),
        borderColor = if (selected) {
            MaterialTheme.colorScheme.primary
        } else {
            MaterialTheme.colorScheme.outline.copy(alpha = 0.25f)
        }
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(text = mode.label, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = mode.description,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            RadioButton(selected = selected, onClick = null)
        }
    }
}
