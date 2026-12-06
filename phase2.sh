#!/usr/bin/env bash
# HCC CALLGUARD - Phase 2 generator (Permissions & Call Screening Setup).
# Run from the repo root (~/hcc-callguard) after Phase 1 has built successfully.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/features/dashboard" ]; then
  echo "ERROR: Phase 1 files not found. Run this inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/features/setup" ]; then
  echo "ERROR: Phase 2 already applied. Not overwriting."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

# rep FILE  <<'EOF' old text / @@@@ / new text EOF  - exact, single-match replacement.
PYREP='
import sys
path = sys.argv[1]
spec = sys.stdin.read()
parts = spec.split("\n@@@@\n")
if len(parts) != 2:
    sys.exit("ERROR: bad replacement spec for " + path)
old = parts[0].strip("\n")
new = parts[1].rstrip("\n")
text = open(path).read()
n = text.count(old)
if n != 1:
    sys.exit("ERROR: expected exactly 1 match in " + path + " but found " + str(n) + " for: " + old[:70])
open(path, "w").write(text.replace(old, new))
'
rep() { python3 -c "$PYREP" "$1"; }

# ================================================================ EDITS TO EXISTING FILES
MANIFEST=app/src/main/AndroidManifest.xml

rep $MANIFEST <<'EOF'
    <!-- Phase 0: no permissions are requested. -->
@@@@
    <!-- Phase 2: Contacts is used only to check whether a caller is saved.
         The call log permission is intentionally not requested. -->
    <uses-permission android:name="android.permission.READ_CONTACTS" />
EOF

rep $MANIFEST <<'EOF'
        <!-- WorkManager is initialised by CallGuardApp (Hilt worker factory). -->
@@@@
        <!-- Required for Android to offer the call screening role to this app. -->
        <service
            android:name=".service.HccCallScreeningService"
            android:exported="true"
            android:permission="android.permission.BIND_SCREENING_SERVICE">
            <intent-filter>
                <action android:name="android.telecom.CallScreeningService" />
            </intent-filter>
        </service>

        <!-- WorkManager is initialised by CallGuardApp (Hilt worker factory). -->
EOF

rep $B/navigation/Routes.kt <<'EOF'
    const val ONBOARDING = "onboarding"
@@@@
    const val ONBOARDING = "onboarding"
    const val SETUP = "setup"
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
import `in`.hariom.callguard.features.settings.SettingsScreen
@@@@
import `in`.hariom.callguard.features.settings.SettingsScreen
import `in`.hariom.callguard.features.setup.SetupWizardScreen
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
    val goBack: () -> Unit = { navController.popBackStack() }
@@@@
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
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
                        navController.navigate(Routes.DASHBOARD) {
                            popUpTo(Routes.ONBOARDING) { inclusive = true }
                        }
@@@@
                        navController.navigate(Routes.SETUP) {
                            popUpTo(Routes.ONBOARDING) { inclusive = true }
                        }
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
            composable(Routes.DASHBOARD) {
                DashboardScreen(onOpenScreen = openScreen, onOpenTab = openTab)
            }
@@@@
            composable(Routes.SETUP) { SetupWizardScreen(onExit = exitSetup) }

            composable(Routes.DASHBOARD) {
                DashboardScreen(
                    onOpenScreen = openScreen,
                    onOpenTab = openTab,
                    onOpenSetup = openSetup
                )
            }
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
            composable(Routes.PROTECTION) { ProtectionScreen(onOpenScreen = openScreen) }
@@@@
            composable(Routes.PROTECTION) {
                ProtectionScreen(onOpenScreen = openScreen, onOpenSetup = openSetup)
            }
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
import `in`.hariom.callguard.features.protection.ProtectionViewModel
@@@@
import `in`.hariom.callguard.features.protection.ProtectionViewModel
import `in`.hariom.callguard.features.setup.SetupViewModel
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.ReadinessCard
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
    onOpenTab: (String) -> Unit,
    viewModel: ProtectionViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
@@@@
    onOpenTab: (String) -> Unit,
    onOpenSetup: () -> Unit,
    viewModel: ProtectionViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()
    OnActivityResume { setupViewModel.refresh(false) }
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
            EngineNotice()
@@@@
            ReadinessCard(readiness = readiness, onClick = onOpenSetup)

            EngineNotice()
EOF

rep $B/features/protection/ProtectionScreen.kt <<'EOF'
import `in`.hariom.callguard.domain.model.ProtectionMode
@@@@
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.features.setup.SetupViewModel
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.ReadinessCard
EOF

rep $B/features/protection/ProtectionScreen.kt <<'EOF'
    onOpenScreen: (String) -> Unit,
    viewModel: ProtectionViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
@@@@
    onOpenScreen: (String) -> Unit,
    onOpenSetup: () -> Unit,
    viewModel: ProtectionViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()
    OnActivityResume { setupViewModel.refresh(false) }
EOF

rep $B/features/protection/ProtectionScreen.kt <<'EOF'
            EngineNotice()
@@@@
            ReadinessCard(readiness = readiness, onClick = onOpenSetup)

            EngineNotice()
EOF

rep $B/features/protection/ProtectionViewModel.kt <<'EOF'
    fun setMode(mode: ProtectionMode) = request(uiState.value.enabled, mode)
@@@@
    fun setMode(mode: ProtectionMode) = request(uiState.value.enabled, mode)

    /** Sets both values in one decision, so the Strict warning sees the final combination. */
    fun setProtection(enabled: Boolean, mode: ProtectionMode) = request(enabled, mode)
EOF

rep $B/domain/repository/SettingsRepository.kt <<'EOF'
    val onboardingCompleted: Flow<Boolean>
@@@@
    val onboardingCompleted: Flow<Boolean>
    val contactsPermissionRequested: Flow<Boolean>
EOF

rep $B/domain/repository/SettingsRepository.kt <<'EOF'
    suspend fun setOnboardingCompleted(completed: Boolean)
@@@@
    suspend fun setOnboardingCompleted(completed: Boolean)
    suspend fun setContactsPermissionRequested(requested: Boolean)
EOF

rep $B/data/settings/SettingsRepositoryImpl.kt <<'EOF'
    override suspend fun setOnboardingCompleted(completed: Boolean) {
        dataStore.edit { it[KEY_ONBOARDING_COMPLETED] = completed }
    }
@@@@
    override suspend fun setOnboardingCompleted(completed: Boolean) {
        dataStore.edit { it[KEY_ONBOARDING_COMPLETED] = completed }
    }

    override val contactsPermissionRequested: Flow<Boolean> =
        preferences.map { it[KEY_CONTACTS_REQUESTED] ?: false }

    override suspend fun setContactsPermissionRequested(requested: Boolean) {
        dataStore.edit { it[KEY_CONTACTS_REQUESTED] = requested }
    }
EOF

rep $B/data/settings/SettingsRepositoryImpl.kt <<'EOF'
        val KEY_ONBOARDING_COMPLETED = booleanPreferencesKey("onboarding_completed")
@@@@
        val KEY_ONBOARDING_COMPLETED = booleanPreferencesKey("onboarding_completed")
        val KEY_CONTACTS_REQUESTED = booleanPreferencesKey("contacts_permission_requested")
EOF

sed -i 's/versionCode = 2$/versionCode = 3/; s/versionName = "0.2.0"/versionName = "0.3.0"/' app/build.gradle.kts

rep CHANGELOG.md <<'EOF'
## [0.2.0] - Phase 1
@@@@
## [0.3.0] - Phase 2

### Added
- Setup wizard (6 steps): welcome, how call screening works, Contacts permission,
  call screening role, readiness check, enable protection.
- READ_CONTACTS runtime permission flow with granted / not asked / denied / blocked states
  and a shortcut to Android app settings when Android will not ask again.
- Call screening role request through RoleManager, with detection of role loss on resume.
- Protection readiness indicator on the Dashboard and Protection screens.
- Declared `HccCallScreeningService` (BIND_SCREENING_SERVICE) so Android can offer the role.
- Unit tests for permission status and readiness logic.

### Notes
- The service allows every call in this phase. Call blocking arrives in Phase 3.
- READ_CALL_LOG is not requested.

## [0.2.0] - Phase 1
EOF

rep README.md <<'EOF'
**Phase 1: premium UI and navigation.** All 14 screens exist, with bottom navigation,
Dark / Light / System themes and a selectable accent color.
@@@@
**Phase 2: permissions and call screening setup.** A setup wizard requests Contacts access
and the Android call screening role, and a readiness indicator shows what is missing.
All 14 screens exist, with bottom navigation, Dark / Light / System themes and a
selectable accent color. The only dangerous permission requested is READ_CONTACTS.
EOF

# Placeholder files for packages that now have real content.
rm -f "$B/permissions/.gitkeep" "$B/service/.gitkeep"

# ================================================================ DOMAIN
w $B/domain/model/ContactsPermissionStatus.kt <<'EOF'
package `in`.hariom.callguard.domain.model

enum class ContactsPermissionStatus {
    GRANTED,
    NOT_REQUESTED,
    DENIED,
    PERMANENTLY_DENIED;

    companion object {
        /**
         * Android does not say "permanently denied" directly. The app has asked before,
         * the permission is missing and Android no longer wants us to explain it:
         * the system dialog will not appear again, so the user must use app settings.
         */
        fun resolve(
            granted: Boolean,
            requestedBefore: Boolean,
            shouldShowRationale: Boolean
        ): ContactsPermissionStatus = when {
            granted -> GRANTED
            !requestedBefore -> NOT_REQUESTED
            shouldShowRationale -> DENIED
            else -> PERMANENTLY_DENIED
        }
    }
}
EOF

w $B/domain/model/ScreeningRoleStatus.kt <<'EOF'
package `in`.hariom.callguard.domain.model

enum class ScreeningRoleStatus {
    /** HCC CALLGUARD is the active call screening app. */
    HELD,

    /** The device offers the role, but another app (or none) holds it. */
    NOT_HELD,

    /** The device does not offer the call screening role at all. */
    UNAVAILABLE
}
EOF

w $B/domain/model/ProtectionReadiness.kt <<'EOF'
package `in`.hariom.callguard.domain.model

enum class ReadinessLevel {
    /** Everything needed is in place. */
    READY,

    /** Calls can be screened, but a recommended permission is missing. */
    ATTENTION,

    /** Android will not deliver calls to the app yet. */
    NOT_READY
}

data class ProtectionReadiness(
    val contacts: ContactsPermissionStatus,
    val role: ScreeningRoleStatus
) {
    val level: ReadinessLevel
        get() = when {
            role != ScreeningRoleStatus.HELD -> ReadinessLevel.NOT_READY
            contacts != ContactsPermissionStatus.GRANTED -> ReadinessLevel.ATTENTION
            else -> ReadinessLevel.READY
        }
}
EOF

# ================================================================ PERMISSIONS + SERVICE
w $B/permissions/PermissionChecker.kt <<'EOF'
package `in`.hariom.callguard.permissions

import android.Manifest
import android.app.role.RoleManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.ContextCompat
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.domain.model.ScreeningRoleStatus
import javax.inject.Inject
import javax.inject.Singleton

/** Reads the real Android permission and role state. Nothing here is cached. */
@Singleton
class PermissionChecker @Inject constructor(
    @ApplicationContext private val context: Context
) {

    fun isContactsGranted(): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.READ_CONTACTS) ==
            PackageManager.PERMISSION_GRANTED

    fun screeningRoleStatus(): ScreeningRoleStatus {
        val roleManager = context.getSystemService(RoleManager::class.java)
            ?: return ScreeningRoleStatus.UNAVAILABLE
        if (!roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) {
            return ScreeningRoleStatus.UNAVAILABLE
        }
        return if (roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)) {
            ScreeningRoleStatus.HELD
        } else {
            ScreeningRoleStatus.NOT_HELD
        }
    }

    /** Null when the device does not offer the role. */
    fun createRoleRequestIntent(): Intent? {
        val roleManager = context.getSystemService(RoleManager::class.java) ?: return null
        if (!roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) return null
        return roleManager.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING)
    }
}
EOF

w $B/permissions/SettingsIntents.kt <<'EOF'
package `in`.hariom.callguard.permissions

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings

object SettingsIntents {

    fun appDetails(context: Context): Intent =
        Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", context.packageName, null)
        )

    fun defaultApps(): Intent = Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS)
}

/** Opens a settings screen; falls back, and never crashes if the screen does not exist. */
fun Context.startSettingsIntent(primary: Intent, fallback: Intent? = null) {
    try {
        startActivity(primary)
    } catch (error: ActivityNotFoundException) {
        if (fallback != null) {
            try {
                startActivity(fallback)
            } catch (fallbackError: ActivityNotFoundException) {
                // No settings screen available on this device.
            }
        }
    }
}
EOF

w $B/service/HccCallScreeningService.kt <<'EOF'
package `in`.hariom.callguard.service

import android.telecom.Call
import android.telecom.CallScreeningService

/**
 * Declared so Android can offer ROLE_CALL_SCREENING to HCC CALLGUARD.
 *
 * Phase 2 only: every call is allowed. The decision engine and real blocking arrive
 * in Phase 3. A default CallResponse allows the call and changes nothing.
 */
class HccCallScreeningService : CallScreeningService() {

    override fun onScreenCall(callDetails: Call.Details) {
        respondToCall(callDetails, CallResponse.Builder().build())
    }
}
EOF

# ================================================================ UI HELPERS
w $B/ui/components/ActivityLifecycle.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.LifecycleOwner

tailrec fun Context.findActivity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.findActivity()
    else -> null
}

/**
 * Runs [action] every time the app returns to the foreground, including the first time
 * the screen appears. This is how permission or role changes made in Android settings
 * are noticed.
 */
@Composable
fun OnActivityResume(action: () -> Unit) {
    val context = LocalContext.current
    val currentAction by rememberUpdatedState(action)
    DisposableEffect(context) {
        val owner = context.findActivity() as? LifecycleOwner
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) currentAction()
        }
        owner?.lifecycle?.addObserver(observer)
        onDispose { owner?.lifecycle?.removeObserver(observer) }
    }
}
EOF

w $B/ui/components/ReadinessCard.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Error
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.domain.model.ProtectionReadiness
import `in`.hariom.callguard.domain.model.ReadinessLevel
import `in`.hariom.callguard.domain.model.ScreeningRoleStatus
import `in`.hariom.callguard.ui.theme.StatusAmber
import `in`.hariom.callguard.ui.theme.StatusGreen
import `in`.hariom.callguard.ui.theme.StatusRed

/** Protection readiness indicator. Tapping opens the setup wizard. */
@Composable
fun ReadinessCard(
    readiness: ProtectionReadiness,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val level = readiness.level
    val icon = when (level) {
        ReadinessLevel.READY -> Icons.Filled.CheckCircle
        ReadinessLevel.ATTENTION -> Icons.Filled.Warning
        ReadinessLevel.NOT_READY -> Icons.Filled.Error
    }
    val tint = when (level) {
        ReadinessLevel.READY -> StatusGreen
        ReadinessLevel.ATTENTION -> StatusAmber
        ReadinessLevel.NOT_READY -> StatusRed
    }
    val title = when (level) {
        ReadinessLevel.READY -> "Ready for protection"
        ReadinessLevel.ATTENTION -> "Setup needs attention"
        ReadinessLevel.NOT_READY ->
            if (readiness.role == ScreeningRoleStatus.UNAVAILABLE) {
                "Call screening unavailable"
            } else {
                "Setup required"
            }
    }
    val body = when (level) {
        ReadinessLevel.READY ->
            "Contacts access and the call screening role are both set."
        ReadinessLevel.ATTENTION ->
            "HCC CALLGUARD is your call screening app, but Contacts access is missing. " +
                "Strict mode needs it."
        ReadinessLevel.NOT_READY ->
            if (readiness.role == ScreeningRoleStatus.UNAVAILABLE) {
                "This device does not offer the call screening role, so calls cannot be screened here."
            } else {
                "Choose HCC CALLGUARD as your call screening app to get started."
            }
    }

    PremiumCard(modifier = modifier, onClick = onClick) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Icon(imageVector = icon, contentDescription = null, tint = tint)
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Text(text = title, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = body,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            Icon(
                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}
EOF

# ================================================================ SETUP FEATURE
w $B/features/setup/SetupViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.setup

import android.content.Intent
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ContactsPermissionStatus
import `in`.hariom.callguard.domain.model.ProtectionReadiness
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.permissions.PermissionChecker
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class SetupViewModel @Inject constructor(
    private val permissionChecker: PermissionChecker,
    private val settings: SettingsRepository
) : ViewModel() {

    private val showRationale = MutableStateFlow(false)
    private val refreshTick = MutableStateFlow(0)

    val readiness: StateFlow<ProtectionReadiness> = combine(
        settings.contactsPermissionRequested,
        showRationale,
        refreshTick
    ) { requestedBefore, rationale, _ ->
        compute(requestedBefore, rationale)
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = compute(requestedBefore = false, rationale = false)
    )

    /** Re-reads the real permission and role state, for example after returning from Settings. */
    fun refresh(shouldShowRationale: Boolean) {
        showRationale.value = shouldShowRationale
        refreshTick.value = refreshTick.value + 1
    }

    fun onContactsResult(shouldShowRationale: Boolean) {
        viewModelScope.launch {
            settings.setContactsPermissionRequested(true)
            refresh(shouldShowRationale)
        }
    }

    fun roleRequestIntent(): Intent? = permissionChecker.createRoleRequestIntent()

    private fun compute(requestedBefore: Boolean, rationale: Boolean) = ProtectionReadiness(
        contacts = ContactsPermissionStatus.resolve(
            granted = permissionChecker.isContactsGranted(),
            requestedBefore = requestedBefore,
            shouldShowRationale = rationale
        ),
        role = permissionChecker.screeningRoleStatus()
    )
}
EOF

w $B/features/setup/SetupWizardScreen.kt <<'EOF'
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
                                        "does not listen to calls and does not declare internet access."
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
EOF

# ================================================================ TESTS
w $T/domain/model/ContactsPermissionStatusTest.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ContactsPermissionStatusTest {

    @Test
    fun granted_winsOverEverythingElse() {
        assertEquals(
            ContactsPermissionStatus.GRANTED,
            ContactsPermissionStatus.resolve(granted = true, requestedBefore = false, shouldShowRationale = false)
        )
        assertEquals(
            ContactsPermissionStatus.GRANTED,
            ContactsPermissionStatus.resolve(granted = true, requestedBefore = true, shouldShowRationale = true)
        )
    }

    @Test
    fun neverAsked_isNotRequested() {
        assertEquals(
            ContactsPermissionStatus.NOT_REQUESTED,
            ContactsPermissionStatus.resolve(granted = false, requestedBefore = false, shouldShowRationale = false)
        )
    }

    @Test
    fun deniedOnce_canAskAgain() {
        assertEquals(
            ContactsPermissionStatus.DENIED,
            ContactsPermissionStatus.resolve(granted = false, requestedBefore = true, shouldShowRationale = true)
        )
    }

    @Test
    fun deniedWithoutRationale_isPermanentlyDenied() {
        assertEquals(
            ContactsPermissionStatus.PERMANENTLY_DENIED,
            ContactsPermissionStatus.resolve(granted = false, requestedBefore = true, shouldShowRationale = false)
        )
    }
}
EOF

w $T/domain/model/ProtectionReadinessTest.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ProtectionReadinessTest {

    @Test
    fun roleAndContacts_isReady() {
        val readiness = ProtectionReadiness(ContactsPermissionStatus.GRANTED, ScreeningRoleStatus.HELD)
        assertEquals(ReadinessLevel.READY, readiness.level)
    }

    @Test
    fun roleWithoutContacts_needsAttention() {
        ContactsPermissionStatus.entries
            .filter { it != ContactsPermissionStatus.GRANTED }
            .forEach { contacts ->
                val readiness = ProtectionReadiness(contacts, ScreeningRoleStatus.HELD)
                assertEquals(ReadinessLevel.ATTENTION, readiness.level)
            }
    }

    @Test
    fun withoutRole_isNeverReady_evenWithContacts() {
        val notHeld = ProtectionReadiness(ContactsPermissionStatus.GRANTED, ScreeningRoleStatus.NOT_HELD)
        val unavailable = ProtectionReadiness(ContactsPermissionStatus.GRANTED, ScreeningRoleStatus.UNAVAILABLE)
        assertEquals(ReadinessLevel.NOT_READY, notHeld.level)
        assertEquals(ReadinessLevel.NOT_READY, unavailable.level)
    }
}
EOF

echo
echo "Phase 2 files created. Next: commit, push and watch the build."
