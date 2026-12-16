package `in`.hariom.callguard.service

import android.app.Notification
import android.app.PendingIntent
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import dagger.hilt.android.AndroidEntryPoint
import `in`.hariom.callguard.data.region.HomeRegionProvider
import `in`.hariom.callguard.domain.automation.AutomationReconciler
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
    @Inject lateinit var automation: AutomationReconciler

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
        try {
            automation.reconcile()
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            // Automation must never stop a notification from being handled.
        }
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
