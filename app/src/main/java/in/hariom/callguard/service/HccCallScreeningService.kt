package `in`.hariom.callguard.service

import android.telecom.Call
import android.telecom.CallScreeningService
import android.telecom.TelecomManager
import dagger.hilt.android.AndroidEntryPoint
import `in`.hariom.callguard.data.region.HomeRegionProvider
import `in`.hariom.callguard.domain.automation.AutomationReconciler
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
import `in`.hariom.callguard.domain.firewall.CallerIdPresentation
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.firewall.RepeatedCallTracker
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import `in`.hariom.callguard.domain.engine.RecentCallGuard
import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionState
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
import javax.inject.Inject
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Screens incoming calls locally. No network access. Work happens off the main thread, and
 * if anything is slow or fails the call is allowed (fail open) so a caller is never blocked
 * by a bug.
 */
@AndroidEntryPoint
class HccCallScreeningService : CallScreeningService() {

    @Inject lateinit var engine: CallDecisionEngine
    @Inject lateinit var protectionStateRepository: ProtectionStateRepository
    @Inject lateinit var blockedCalls: BlockedCallRepository
    @Inject lateinit var recentCalls: RecentCallGuard
    @Inject lateinit var notifier: ProtectionNotifier
    @Inject lateinit var firewallRules: FirewallRuleRepository
    @Inject lateinit var homeRegions: HomeRegionProvider
    @Inject lateinit var repeatedCalls: RepeatedCallTracker
    @Inject lateinit var contactLookup: ContactLookupRepository
    @Inject lateinit var automation: AutomationReconciler

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    override fun onScreenCall(callDetails: Call.Details) {
        scope.launch { screen(callDetails) }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private suspend fun screen(details: Call.Details) {
        val key = "${details.creationTimeMillis}|${details.handle?.schemeSpecificPart.orEmpty()}"
        when (val claim = recentCalls.claim(key, System.currentTimeMillis())) {
            is RecentCallGuard.Claim.Duplicate -> respond(details, claim.result.await())
            is RecentCallGuard.Claim.First -> screenFirst(details, claim)
        }
    }

    private suspend fun screenFirst(details: Call.Details, claim: RecentCallGuard.Claim.First) {
        val number = extractNumber(details)
        var state: ProtectionState? = null
        var decision = CallDecision(CallAction.ALLOW, DecisionReason.INTERNAL_ERROR)
        try {
            decision = withTimeoutOrNull(DECISION_TIMEOUT_MILLIS) {
                reconcileAutomation()
                val current = protectionStateRepository.get()
                state = current
                engine.decide(
                    isIncoming = details.callDirection == Call.Details.DIRECTION_INCOMING,
                    number = number,
                    enabled = current.enabled,
                    mode = current.mode,
                    rules = current.rules,
                    firewall = buildFirewallInput(current.enabled, number, details)
                )
            } ?: CallDecision(CallAction.ALLOW, DecisionReason.SCREENING_TIMEOUT)
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            decision = CallDecision(CallAction.ALLOW, DecisionReason.INTERNAL_ERROR)
        } finally {
            claim.result.complete(decision)
        }

        respond(details, decision)
        afterResponse(decision, number, state)
    }

    /**
     * Only loads firewall data when protection is ON and rules exist. Repeated-caller counts
     * are kept in memory only, and only while a repeated-caller rule is enabled.
     */
    private suspend fun buildFirewallInput(
        enabled: Boolean,
        number: NormalizedNumber,
        details: Call.Details
    ): FirewallInput {
        if (!enabled || details.callDirection != Call.Details.DIRECTION_INCOMING) {
            return FirewallInput()
        }
        val rules = firewallRules.enabledRules()
        if (rules.isEmpty()) return FirewallInput()

        val now = System.currentTimeMillis()
        val callTimes = if (
            number is NormalizedNumber.Valid &&
            rules.any { it.type == FirewallRuleType.REPEATED_CALLER }
        ) {
            repeatedCalls.record(number.canonical, now)
        } else {
            emptyList()
        }
        return FirewallInput(
            rules = rules,
            homeRegion = homeRegions.region(),
            presentation = presentationOf(details),
            callTimesMillis = callTimes,
            nowMillis = now
        )
    }

    /**
     * Only a blacklisted number can also be a saved contact, so that is the only case where a
     * name is looked up. It is stored with the record so the history stays readable.
     */
    private suspend fun contactNameFor(number: NormalizedNumber, decision: CallDecision): String? {
        if (decision.reason != DecisionReason.BLACKLISTED || number !is NormalizedNumber.Valid) {
            return null
        }
        return (contactLookup.lookup(number) as? ContactLookupResult.Saved)?.displayName
    }

    /**
     * A schedule may have started or ended while Android was delaying background work. Checking
     * here means a call is always screened with the state the schedules say should apply now.
     */
    private suspend fun reconcileAutomation() {
        try {
            automation.reconcile()
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            // Automation must never stop a call from being screened.
        }
    }

    private fun presentationOf(details: Call.Details): CallerIdPresentation =
        when (details.handlePresentation) {
            TelecomManager.PRESENTATION_RESTRICTED -> CallerIdPresentation.RESTRICTED
            TelecomManager.PRESENTATION_UNKNOWN -> CallerIdPresentation.UNKNOWN
            TelecomManager.PRESENTATION_PAYPHONE -> CallerIdPresentation.PAYPHONE
            else -> CallerIdPresentation.ALLOWED
        }

    private fun extractNumber(details: Call.Details): NormalizedNumber {
        if (details.handlePresentation != TelecomManager.PRESENTATION_ALLOWED) {
            return NormalizedNumber.Hidden
        }
        return PhoneNumberNormalizer.normalize(details.handle?.schemeSpecificPart)
    }

    private fun respond(details: Call.Details, decision: CallDecision) {
        val response = if (decision.action == CallAction.BLOCK) {
            // Disallow + reject: the call does not ring. No missed-call notification is shown.
            // The system call log is left to Android's default behaviour.
            CallResponse.Builder()
                .setDisallowCall(true)
                .setRejectCall(true)
                .setSkipNotification(true)
                .build()
        } else {
            CallResponse.Builder().build()
        }
        respondToCall(details, response)
    }

    /** Bookkeeping runs after the answer is sent, and can never change it. */
    private suspend fun afterResponse(
        decision: CallDecision,
        number: NormalizedNumber,
        state: ProtectionState?
    ) {
        try {
            if (decision.action == CallAction.BLOCK) {
                blockedCalls.record(
                    number = number as? NormalizedNumber.Valid,
                    reason = decision.reason,
                    mode = state?.mode ?: ProtectionMode.SMART,
                    ruleLabel = decision.ruleLabel,
                    ruleId = decision.ruleId,
                    contactName = contactNameFor(number, decision)
                )
            }
            when (decision.reason) {
                DecisionReason.CONTACTS_PERMISSION_MISSING -> {
                    if (state != null && !state.pauseNotified) {
                        notifier.notifyProtectionPaused()
                        protectionStateRepository.setPauseNotified(true)
                    }
                }

                DecisionReason.SAVED_CONTACT,
                DecisionReason.UNSAVED_STRICT,
                DecisionReason.UNKNOWN_CALLER_SMART,
                DecisionReason.FIREWALL_RULE -> {
                    if (state?.pauseNotified == true) {
                        protectionStateRepository.setPauseNotified(false)
                    }
                }

                else -> Unit
            }
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            // Ignore: logging a call must never affect screening.
        }
    }

    private companion object {
        /** Android's screening deadline is about 5 seconds; stay well inside it. */
        const val DECISION_TIMEOUT_MILLIS = 3_000L
    }
}
