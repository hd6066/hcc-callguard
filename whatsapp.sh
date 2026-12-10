#!/usr/bin/env bash
# HCC CALLGUARD - WhatsApp notification management (hide messages, try to decline calls).
# Run from the repo root (~/hcc-callguard) after the Phase 6 build has passed.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -f "$B/domain/model/BlockedCallFilter.kt" ]; then
  echo "ERROR: Phase 6 files not found. Run this inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/domain/whatsapp" ]; then
  echo "ERROR: WhatsApp support already applied. Not overwriting."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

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

sed -i 's/?.toIntOrNull() ?: 8$/?.toIntOrNull() ?: 9/; s/?: "0.8.0"$/?: "0.9.0"/' app/build.gradle.kts

# ================================================================ EDITS TO EXISTING FILES
rep app/src/main/AndroidManifest.xml <<'EOF'
        <!-- Hands a downloaded update to Android's installer. -->
@@@@
        <!-- Lets the user choose to manage WhatsApp notifications. Only used after the user
             turns on Notification access for this app in Android settings. -->
        <service
            android:name=".service.WhatsAppNotificationService"
            android:exported="true"
            android:label="@string/app_name"
            android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE">
            <intent-filter>
                <action android:name="android.service.notification.NotificationListenerService" />
            </intent-filter>
        </service>

        <!-- Hands a downloaded update to Android's installer. -->
EOF

rep $B/permissions/SettingsIntents.kt <<'EOF'
    fun defaultApps(): Intent = Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS)
@@@@
    fun defaultApps(): Intent = Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS)

    fun notificationListenerSettings(): Intent =
        Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
EOF

rep $B/navigation/Routes.kt <<'EOF'
    const val UPDATE = "update"
@@@@
    const val UPDATE = "update"
    const val WHATSAPP = "whatsapp"
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
import `in`.hariom.callguard.features.update.AppUpdateScreen
@@@@
import `in`.hariom.callguard.features.update.AppUpdateScreen
import `in`.hariom.callguard.features.whatsapp.WhatsAppScreen
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
            composable(Routes.UPDATE) { AppUpdateScreen(onBack = goBack) }
@@@@
            composable(Routes.UPDATE) { AppUpdateScreen(onBack = goBack) }
            composable(Routes.WHATSAPP) { WhatsAppScreen(onBack = goBack) }
EOF

rep $B/features/protection/ProtectionScreen.kt <<'EOF'
import androidx.compose.material.icons.filled.Lock
@@@@
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Notifications
EOF

rep $B/features/protection/ProtectionScreen.kt <<'EOF'
                onClick = { onOpenScreen(Routes.AUTOMATION) }
            )
@@@@
                onClick = { onOpenScreen(Routes.AUTOMATION) }
            )
            NavRow(
                icon = Icons.Filled.Notifications,
                title = "WhatsApp",
                subtitle = "Hide messages and decline calls from unknown senders",
                onClick = { onOpenScreen(Routes.WHATSAPP) }
            )
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
@@@@
import `in`.hariom.callguard.data.whatsapp.WhatsAppSettingsRepositoryImpl
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    ): FirewallRuleRepository
@@@@
    ): FirewallRuleRepository

    @Binds
    @Singleton
    abstract fun bindWhatsAppSettingsRepository(
        impl: WhatsAppSettingsRepositoryImpl
    ): WhatsAppSettingsRepository
EOF

rep $B/features/privacy/PrivacySecurityScreen.kt <<'EOF'
"on this device and is never uploaded.",
@@@@
"on this device and is never uploaded. If you turn on WhatsApp management, only the " +
                            "sender and type of WhatsApp notifications are read, never the message text.",
EOF

rep README.md <<'EOF'
Automation, analytics and backup screens show empty states until their phases are built.
@@@@
**WhatsApp (optional, off by default).** With Notification access turned on by you, HCC
CALLGUARD can hide message notifications from unknown WhatsApp senders and try to press
WhatsApp's own Decline button on their calls, using the same rules as phone calls. It cannot
block WhatsApp messages or calls, because they do not pass through Android's call screening.
It only looks at WhatsApp notifications, reads the sender and type, never the message text,
and stores nothing but counters.
Automation, analytics and backup screens show empty states until their phases are built.
EOF

rep CHANGELOG.md <<'EOF'
## [0.8.0] - Phase 6
@@@@
## [0.9.0] - WhatsApp management

### Added
- Optional WhatsApp screen (Protection, WhatsApp). Off by default.
- Hides message notifications from unknown senders and tries to press WhatsApp's Decline
  button on calls from unknown senders, using the same engine as phone calls (mode, whitelist,
  blacklist, emergency numbers, firewall rules, saved contacts).
- Only WhatsApp and WhatsApp Business notifications are looked at. Group chats, group
  summaries, ongoing calls and every other app are ignored. Message text is never read.
- Editable Decline button words, because WhatsApp's wording depends on language and version.
- Counters and a last-event line for checking that it works; no sender data is stored.
- Notification access status with steps for Android's restricted-settings block.
- Unit tests for the notification classifier, sender detection and Decline button lookup.

### Notes
- Messages cannot be blocked and calls cannot be rejected through Android; this only hides
  notifications and presses a button WhatsApp provides, which can stop working after a
  WhatsApp update. Senders shown as a saved name are treated as known and left alone.

## [0.8.0] - Phase 6
EOF

# ================================================================ DOMAIN
w $B/domain/model/WhatsAppSettings.kt <<'EOF'
package `in`.hariom.callguard.domain.model

data class WhatsAppSettings(
    val enabled: Boolean = false,
    val hideMessages: Boolean = true,
    val declineCalls: Boolean = true,
    val declineKeywords: String = DEFAULT_DECLINE_KEYWORDS,
    val hiddenCount: Int = 0,
    val declinedCount: Int = 0,
    val declineMissingCount: Int = 0,
    val lastEvent: String = "",
    val lastEventMillis: Long = 0L
) {
    companion object {
        const val DEFAULT_DECLINE_KEYWORDS = "decline, reject, अस्वीकार"
    }
}
EOF

w $B/domain/repository/WhatsAppSettingsRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.WhatsAppSettings
import kotlinx.coroutines.flow.Flow

interface WhatsAppSettingsRepository {
    val settings: Flow<WhatsAppSettings>
    suspend fun get(): WhatsAppSettings

    suspend fun setEnabled(enabled: Boolean)
    suspend fun setHideMessages(enabled: Boolean)
    suspend fun setDeclineCalls(enabled: Boolean)
    suspend fun setDeclineKeywords(keywords: String)

    /** A short, anonymous description such as "Message hidden". Never a name or number. */
    suspend fun recordEvent(text: String, nowMillis: Long)

    suspend fun countHidden()
    suspend fun countDeclined()
    suspend fun countDeclineMissing()
}
EOF

w $B/domain/whatsapp/WhatsAppNotificationClassifier.kt <<'EOF'
package `in`.hariom.callguard.domain.whatsapp

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import java.util.Locale

enum class WhatsAppEvent {
    /** A ringing call, not yet answered. */
    INCOMING_CALL,

    /** A call that is ongoing or otherwise not ringing. Never touched. */
    OTHER_CALL,

    /** A message from a single chat. */
    MESSAGE,

    /** Group chats, summaries and anything else. Never touched. */
    IGNORED
}

/** The only parts of a notification this feature looks at. The message text is not one of them. */
data class WhatsAppNotificationInfo(
    val category: String?,
    val isGroupSummary: Boolean,
    val isGroupConversation: Boolean,
    val showsChronometer: Boolean,
    val hasFullScreenIntent: Boolean,
    val actionTitles: List<String>
)

object WhatsAppNotificationClassifier {

    const val CATEGORY_CALL = "call"
    const val CATEGORY_MESSAGE = "msg"

    private val NUMBER_SEPARATORS: Set<Char> = setOf(
        '+', ' ', '-', '(', ')', '.',
        '\u00A0', '\u202F', '\u200E', '\u200F',
        '\u202A', '\u202B', '\u202C', '\u202D', '\u202E'
    )

    private const val MIN_NUMBER_DIGITS = 7

    fun classify(info: WhatsAppNotificationInfo): WhatsAppEvent {
        if (info.isGroupSummary || info.isGroupConversation) return WhatsAppEvent.IGNORED
        val looksRinging = info.actionTitles.size >= 2 && !info.showsChronometer
        return when {
            info.category == CATEGORY_CALL ->
                if (looksRinging) WhatsAppEvent.INCOMING_CALL else WhatsAppEvent.OTHER_CALL
            info.category == CATEGORY_MESSAGE -> WhatsAppEvent.MESSAGE
            info.category == null && info.hasFullScreenIntent && looksRinging ->
                WhatsAppEvent.INCOMING_CALL
            else -> WhatsAppEvent.IGNORED
        }
    }

    /**
     * WhatsApp shows a sender's phone number as the title when the sender is not in the phone's
     * contacts, and a name otherwise. Only a title that is purely a phone number is treated as
     * an unknown sender; a name is left alone.
     */
    fun senderNumber(title: String?): NormalizedNumber.Valid? {
        val text = title?.trim().orEmpty()
        if (text.isEmpty()) return null
        if (text.any { it !in '0'..'9' && it !in NUMBER_SEPARATORS }) return null
        if (text.count { it in '0'..'9' } < MIN_NUMBER_DIGITS) return null
        return PhoneNumberNormalizer.normalize(text) as? NormalizedNumber.Valid
    }

    /** Words are comma separated, compared in lower case. */
    fun parseKeywords(text: String): List<String> =
        text.split(',')
            .map { it.trim().lowercase(Locale.ROOT) }
            .filter { it.isNotEmpty() }

    /** Index of the first button whose label contains one of the words, or null. */
    fun findDeclineAction(actionTitles: List<String>, keywords: List<String>): Int? {
        if (keywords.isEmpty()) return null
        val index = actionTitles.indexOfFirst { title ->
            val label = title.lowercase(Locale.ROOT)
            keywords.any { label.contains(it) }
        }
        return index.takeIf { it >= 0 }
    }
}
EOF

# ================================================================ PERMISSIONS + DATA
w $B/permissions/NotificationAccessChecker.kt <<'EOF'
package `in`.hariom.callguard.permissions

import android.content.Context
import androidx.core.app.NotificationManagerCompat
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject
import javax.inject.Singleton

/** Whether the user has turned on Notification access for this app in Android settings. */
@Singleton
class NotificationAccessChecker @Inject constructor(
    @ApplicationContext private val context: Context
) {
    fun isEnabled(): Boolean =
        NotificationManagerCompat.getEnabledListenerPackages(context).contains(context.packageName)
}
EOF

w $B/data/whatsapp/WhatsAppSettingsRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.whatsapp

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import `in`.hariom.callguard.domain.model.WhatsAppSettings
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

@Singleton
class WhatsAppSettingsRepositoryImpl @Inject constructor(
    private val dataStore: DataStore<Preferences>
) : WhatsAppSettingsRepository {

    override val settings: Flow<WhatsAppSettings> = dataStore.data
        .catch { error -> if (error is IOException) emit(emptyPreferences()) else throw error }
        .map { prefs ->
            val defaults = WhatsAppSettings()
            WhatsAppSettings(
                enabled = prefs[KEY_ENABLED] ?: defaults.enabled,
                hideMessages = prefs[KEY_HIDE_MESSAGES] ?: defaults.hideMessages,
                declineCalls = prefs[KEY_DECLINE_CALLS] ?: defaults.declineCalls,
                declineKeywords = prefs[KEY_KEYWORDS] ?: defaults.declineKeywords,
                hiddenCount = prefs[KEY_HIDDEN] ?: 0,
                declinedCount = prefs[KEY_DECLINED] ?: 0,
                declineMissingCount = prefs[KEY_MISSING] ?: 0,
                lastEvent = prefs[KEY_LAST_EVENT].orEmpty(),
                lastEventMillis = prefs[KEY_LAST_EVENT_TIME] ?: 0L
            )
        }

    override suspend fun get(): WhatsAppSettings = settings.first()

    override suspend fun setEnabled(enabled: Boolean) {
        dataStore.edit { it[KEY_ENABLED] = enabled }
    }

    override suspend fun setHideMessages(enabled: Boolean) {
        dataStore.edit { it[KEY_HIDE_MESSAGES] = enabled }
    }

    override suspend fun setDeclineCalls(enabled: Boolean) {
        dataStore.edit { it[KEY_DECLINE_CALLS] = enabled }
    }

    override suspend fun setDeclineKeywords(keywords: String) {
        dataStore.edit { it[KEY_KEYWORDS] = keywords.trim() }
    }

    override suspend fun recordEvent(text: String, nowMillis: Long) {
        dataStore.edit {
            it[KEY_LAST_EVENT] = text
            it[KEY_LAST_EVENT_TIME] = nowMillis
        }
    }

    override suspend fun countHidden() = increment(KEY_HIDDEN)

    override suspend fun countDeclined() = increment(KEY_DECLINED)

    override suspend fun countDeclineMissing() = increment(KEY_MISSING)

    private suspend fun increment(key: Preferences.Key<Int>) {
        dataStore.edit { it[key] = (it[key] ?: 0) + 1 }
    }

    private companion object {
        val KEY_ENABLED = booleanPreferencesKey("whatsapp_enabled")
        val KEY_HIDE_MESSAGES = booleanPreferencesKey("whatsapp_hide_messages")
        val KEY_DECLINE_CALLS = booleanPreferencesKey("whatsapp_decline_calls")
        val KEY_KEYWORDS = stringPreferencesKey("whatsapp_decline_keywords")
        val KEY_HIDDEN = intPreferencesKey("whatsapp_hidden_count")
        val KEY_DECLINED = intPreferencesKey("whatsapp_declined_count")
        val KEY_MISSING = intPreferencesKey("whatsapp_decline_missing_count")
        val KEY_LAST_EVENT = stringPreferencesKey("whatsapp_last_event")
        val KEY_LAST_EVENT_TIME = longPreferencesKey("whatsapp_last_event_time")
    }
}
EOF

# ================================================================ SERVICE
w $B/service/WhatsAppNotificationService.kt <<'EOF'
package `in`.hariom.callguard.service

import android.app.Notification
import android.app.PendingIntent
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import dagger.hilt.android.AndroidEntryPoint
import `in`.hariom.callguard.data.region.HomeRegionProvider
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.WhatsAppSettings
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
import `in`.hariom.callguard.domain.whatsapp.WhatsAppEvent
import `in`.hariom.callguard.domain.whatsapp.WhatsAppNotificationClassifier
import `in`.hariom.callguard.domain.whatsapp.WhatsAppNotificationInfo
import java.util.concurrent.ConcurrentHashMap
import javax.inject.Inject
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Optional. Android only runs this after the user turns on Notification access for the app.
 *
 * Privacy: notifications from every app other than WhatsApp are ignored before anything is
 * read. For WhatsApp only the notification type, the button labels and the title (the sender)
 * are looked at. The message text is never read, and nothing is stored or sent anywhere.
 */
@AndroidEntryPoint
class WhatsAppNotificationService : NotificationListenerService() {

    @Inject lateinit var engine: CallDecisionEngine
    @Inject lateinit var protectionStateRepository: ProtectionStateRepository
    @Inject lateinit var firewallRules: FirewallRuleRepository
    @Inject lateinit var homeRegions: HomeRegionProvider
    @Inject lateinit var whatsAppSettings: WhatsAppSettingsRepository

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val declineAttempts = ConcurrentHashMap<String, Long>()

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (sbn.packageName !in WHATSAPP_PACKAGES) return
        val notification = sbn.notification ?: return
        val extras = notification.extras
        val actions = notification.actions

        val info = WhatsAppNotificationInfo(
            category = notification.category,
            isGroupSummary = (notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0,
            isGroupConversation = extras.getBoolean(Notification.EXTRA_IS_GROUP_CONVERSATION),
            showsChronometer = extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER),
            hasFullScreenIntent = notification.fullScreenIntent != null,
            actionTitles = actions.orEmpty().map { it.title?.toString().orEmpty() }
        )
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
        scope.launch { handle(sbn.key, sbn.postTime, actions, info, title) }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private suspend fun handle(
        key: String,
        postTime: Long,
        actions: Array<Notification.Action>?,
        info: WhatsAppNotificationInfo,
        title: String?
    ) {
        try {
            val settings = whatsAppSettings.get()
            if (!settings.enabled) return

            when (WhatsAppNotificationClassifier.classify(info)) {
                WhatsAppEvent.MESSAGE -> {
                    if (settings.hideMessages) handleMessage(key, title)
                }

                WhatsAppEvent.INCOMING_CALL -> {
                    if (settings.declineCalls) handleCall(key, postTime, actions, info, title, settings)
                }

                WhatsAppEvent.OTHER_CALL -> Unit

                WhatsAppEvent.IGNORED -> record(
                    "Ignored a notification (category: ${info.category ?: "none"}, " +
                        "${info.actionTitles.size} buttons)"
                )
            }
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            // This listener must never crash or affect WhatsApp.
        }
    }

    private suspend fun handleMessage(key: String, title: String?) {
        val number = WhatsAppNotificationClassifier.senderNumber(title)
        if (number == null) {
            record("Message kept: sender is shown as a name")
            return
        }
        val decision = decideFor(number)
        if (decision.action == CallAction.BLOCK) {
            cancelNotification(key)
            whatsAppSettings.countHidden()
            record("Message notification hidden (${decision.reason.name})")
        } else {
            record("Message kept (${decision.reason.name})")
        }
    }

    private suspend fun handleCall(
        key: String,
        postTime: Long,
        actions: Array<Notification.Action>?,
        info: WhatsAppNotificationInfo,
        title: String?,
        settings: WhatsAppSettings
    ) {
        // Never act on an old notification, and never twice for the same ringing call.
        if (System.currentTimeMillis() - postTime > MAX_CALL_AGE_MILLIS) return
        if (!claimAttempt(key)) return

        val number = WhatsAppNotificationClassifier.senderNumber(title)
        if (number == null) {
            record("Call kept: caller is shown as a name")
            return
        }
        val decision = decideFor(number)
        if (decision.action != CallAction.BLOCK) {
            record("Call kept (${decision.reason.name})")
            return
        }

        val index = WhatsAppNotificationClassifier.findDeclineAction(
            info.actionTitles,
            WhatsAppNotificationClassifier.parseKeywords(settings.declineKeywords)
        )
        val action = index?.let { actions?.getOrNull(it) }
        if (action == null) {
            whatsAppSettings.countDeclineMissing()
            record("Call from an unknown sender: no Decline button found")
            return
        }
        try {
            action.actionIntent.send()
            whatsAppSettings.countDeclined()
            record("Decline button pressed (${decision.reason.name})")
        } catch (error: PendingIntent.CanceledException) {
            whatsAppSettings.countDeclineMissing()
            record("Call from an unknown sender: the Decline button was no longer valid")
        }
    }

    /** Same rules as phone calls: mode, emergency numbers, lists, firewall and saved contacts. */
    private suspend fun decideFor(number: NormalizedNumber.Valid): CallDecision {
        val state = protectionStateRepository.get()
        val rules = if (state.enabled) firewallRules.enabledRules() else emptyList()
        return engine.decide(
            isIncoming = true,
            number = number,
            enabled = state.enabled,
            mode = state.mode,
            rules = state.rules,
            firewall = FirewallInput(rules = rules, homeRegion = homeRegions.region())
        )
    }

    private fun claimAttempt(key: String): Boolean {
        val now = System.currentTimeMillis()
        declineAttempts.entries.removeIf { now - it.value > ATTEMPT_MEMORY_MILLIS }
        return declineAttempts.putIfAbsent(key, now) == null
    }

    private suspend fun record(text: String) {
        whatsAppSettings.recordEvent(text, System.currentTimeMillis())
    }

    private companion object {
        val WHATSAPP_PACKAGES = setOf("com.whatsapp", "com.whatsapp.w4b")
        const val MAX_CALL_AGE_MILLIS = 30_000L
        const val ATTEMPT_MEMORY_MILLIS = 60_000L
    }
}
EOF

# ================================================================ FEATURE
w $B/features/whatsapp/WhatsAppViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.whatsapp

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.WhatsAppSettings
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
import `in`.hariom.callguard.domain.whatsapp.WhatsAppNotificationClassifier
import `in`.hariom.callguard.permissions.NotificationAccessChecker
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class WhatsAppViewModel @Inject constructor(
    private val repository: WhatsAppSettingsRepository,
    private val accessChecker: NotificationAccessChecker
) : ViewModel() {

    val settings: StateFlow<WhatsAppSettings> = repository.settings
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), WhatsAppSettings())

    fun accessEnabled(): Boolean = accessChecker.isEnabled()

    fun setEnabled(enabled: Boolean) {
        viewModelScope.launch { repository.setEnabled(enabled) }
    }

    fun setHideMessages(enabled: Boolean) {
        viewModelScope.launch { repository.setHideMessages(enabled) }
    }

    fun setDeclineCalls(enabled: Boolean) {
        viewModelScope.launch { repository.setDeclineCalls(enabled) }
    }

    /** Returns false when the text holds no usable word. */
    fun saveKeywords(text: String): Boolean {
        if (WhatsAppNotificationClassifier.parseKeywords(text).isEmpty()) return false
        viewModelScope.launch { repository.setDeclineKeywords(text) }
        return true
    }
}
EOF

w $B/features/whatsapp/WhatsAppScreen.kt <<'EOF'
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
EOF

# ================================================================ TESTS
w $T/domain/whatsapp/WhatsAppNotificationClassifierTest.kt <<'EOF'
package `in`.hariom.callguard.domain.whatsapp

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class WhatsAppNotificationClassifierTest {

    private fun info(
        category: String? = null,
        summary: Boolean = false,
        group: Boolean = false,
        chronometer: Boolean = false,
        fullScreen: Boolean = false,
        actions: List<String> = emptyList()
    ) = WhatsAppNotificationInfo(category, summary, group, chronometer, fullScreen, actions)

    private fun classify(info: WhatsAppNotificationInfo) = WhatsAppNotificationClassifier.classify(info)

    // ---- classification

    @Test
    fun singleChatMessage_isAMessage() {
        assertEquals(WhatsAppEvent.MESSAGE, classify(info(category = "msg", actions = listOf("Reply", "Mark as read"))))
    }

    @Test
    fun groupChatsAndSummaries_areIgnored() {
        assertEquals(WhatsAppEvent.IGNORED, classify(info(category = "msg", group = true)))
        assertEquals(WhatsAppEvent.IGNORED, classify(info(category = "msg", summary = true)))
    }

    @Test
    fun ringingCall_hasTwoButtonsAndNoTimer() {
        assertEquals(WhatsAppEvent.INCOMING_CALL, classify(info(category = "call", actions = listOf("Decline", "Answer"))))
    }

    @Test
    fun ongoingCall_isNeverTreatedAsRinging() {
        assertEquals(WhatsAppEvent.OTHER_CALL, classify(info(category = "call", actions = listOf("Hang up"))))
        assertEquals(
            WhatsAppEvent.OTHER_CALL,
            classify(info(category = "call", chronometer = true, actions = listOf("Mute", "Hang up")))
        )
    }

    @Test
    fun callWithoutCategory_needsAFullScreenIntentAndTwoButtons() {
        assertEquals(
            WhatsAppEvent.INCOMING_CALL,
            classify(info(fullScreen = true, actions = listOf("Decline", "Answer")))
        )
        assertEquals(WhatsAppEvent.IGNORED, classify(info(actions = listOf("Decline", "Answer"))))
    }

    @Test
    fun unrelatedNotifications_areIgnored() {
        assertEquals(WhatsAppEvent.IGNORED, classify(info(category = "status")))
        assertEquals(WhatsAppEvent.IGNORED, classify(info()))
    }

    // ---- sender detection

    @Test
    fun phoneNumberTitles_areUnknownSenders() {
        assertEquals("+919876543210", WhatsAppNotificationClassifier.senderNumber("+91 98765 43210")?.canonical)
        assertEquals("9876543210", WhatsAppNotificationClassifier.senderNumber("98765 43210")?.canonical)
        assertNotNull(WhatsAppNotificationClassifier.senderNumber("\u202A+91 98765 43210\u202C"))
    }

    @Test
    fun namesAndOtherTitles_areLeftAlone() {
        assertNull(WhatsAppNotificationClassifier.senderNumber("Asha"))
        assertNull(WhatsAppNotificationClassifier.senderNumber("Family group"))
        assertNull(WhatsAppNotificationClassifier.senderNumber("Asha 98765 43210"))
        assertNull(WhatsAppNotificationClassifier.senderNumber("+91 98765 43210 ~Rahul"))
        assertNull(WhatsAppNotificationClassifier.senderNumber("123456"))
        assertNull(WhatsAppNotificationClassifier.senderNumber(""))
        assertNull(WhatsAppNotificationClassifier.senderNumber(null))
    }

    // ---- decline button lookup

    @Test
    fun keywords_areTrimmedLowerCasedAndNonEmpty() {
        assertEquals(listOf("decline", "reject"), WhatsAppNotificationClassifier.parseKeywords(" Decline, REJECT ,, "))
        assertEquals(emptyList<String>(), WhatsAppNotificationClassifier.parseKeywords(" , ,"))
    }

    @Test
    fun declineButton_isFoundByItsLabel_inAnyPosition() {
        val keywords = listOf("decline", "reject")
        assertEquals(0, WhatsAppNotificationClassifier.findDeclineAction(listOf("Decline", "Answer"), keywords))
        assertEquals(1, WhatsAppNotificationClassifier.findDeclineAction(listOf("Answer", "DECLINE call"), keywords))
    }

    @Test
    fun declineButton_workForOtherLanguagesWhenTheWordIsAdded() {
        val keywords = WhatsAppNotificationClassifier.parseKeywords("decline, अस्वीकार")
        assertEquals(1, WhatsAppNotificationClassifier.findDeclineAction(listOf("जवाब दें", "अस्वीकार करें"), keywords))
    }

    @Test
    fun noMatchingButton_meansNothingIsPressed() {
        val keywords = listOf("decline", "reject")
        assertNull(WhatsAppNotificationClassifier.findDeclineAction(listOf("Answer", "Hang up"), keywords))
        assertNull(WhatsAppNotificationClassifier.findDeclineAction(listOf("Decline"), emptyList()))
        assertNull(WhatsAppNotificationClassifier.findDeclineAction(emptyList(), keywords))
    }
}
EOF

echo
echo "WhatsApp files created. Next: commit, push and watch the build."
