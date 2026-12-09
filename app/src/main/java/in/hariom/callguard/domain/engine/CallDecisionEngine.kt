package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.firewall.CallerIdPresentation
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallMatcher
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import javax.inject.Inject

/**
 * Pure decision logic. Priority:
 * 1. not an incoming call, or protection OFF -> allow
 * 2. no number: the caller-ID firewall rules decide (both modes); otherwise allow
 * 3. invalid number                          -> allow (cannot be identified safely)
 * 4. emergency number                        -> allow, even if blacklisted
 * 5. Strict: blacklist -> block; whitelist -> allow; saved contact -> allow; else block.
 *    Smart:  the enabled lists in the chosen priority order, then firewall number rules,
 *            then optionally block callers that are not in Contacts; otherwise allow.
 * A firewall number rule never blocks a saved contact. Missing Contacts access or a failed
 * lookup never blocks: protection pauses instead. Every decision names the rule behind it.
 */
class CallDecisionEngine @Inject constructor(
    private val contacts: ContactLookupRepository,
    private val numberRules: NumberRuleRepository
) {

    suspend fun decide(
        isIncoming: Boolean,
        number: NormalizedNumber,
        enabled: Boolean,
        mode: ProtectionMode,
        rules: SmartRules = SmartRules(),
        firewall: FirewallInput = FirewallInput()
    ): CallDecision {
        if (!isIncoming) return allow(DecisionReason.NOT_INCOMING_CALL)
        if (!enabled) return allow(DecisionReason.PROTECTION_OFF)

        val valid = when (number) {
            is NormalizedNumber.Valid -> number
            NormalizedNumber.Hidden -> return decideHidden(firewall)
            NormalizedNumber.Invalid -> return allow(DecisionReason.INVALID_NUMBER)
        }

        val trusted = numberRules.findTrusted(valid)
        if (trusted != null && trusted.isEmergency) {
            return allow(DecisionReason.EMERGENCY_NUMBER, trusted.label, whitelistId(trusted))
        }

        return when (mode) {
            ProtectionMode.STRICT -> decideStrict(valid, trusted)
            ProtectionMode.SMART -> decideSmart(valid, trusted, rules, firewall)
        }
    }

    /** Hidden callers are allowed unless the user turned on a matching caller-ID rule. */
    private fun decideHidden(firewall: FirewallInput): CallDecision {
        val wanted = when (firewall.presentation) {
            CallerIdPresentation.RESTRICTED -> FirewallRuleType.HIDDEN_PRIVATE
            CallerIdPresentation.PAYPHONE -> null
            CallerIdPresentation.UNKNOWN,
            CallerIdPresentation.ALLOWED -> FirewallRuleType.HIDDEN_UNAVAILABLE
        }
        val rule = wanted?.let { type ->
            firewall.rules.filter { it.enabled && it.type == type }.minByOrNull { it.priority }
        }
        return if (rule != null) {
            block(DecisionReason.FIREWALL_HIDDEN, rule.name, "firewall:${rule.id}")
        } else {
            allow(DecisionReason.HIDDEN_NUMBER)
        }
    }

    private suspend fun decideStrict(
        number: NormalizedNumber.Valid,
        trusted: NumberMatch?
    ): CallDecision {
        val blocked = numberRules.findBlocked(number)
        if (blocked != null) {
            return block(DecisionReason.BLACKLISTED, blocked.label, blacklistId(blocked))
        }
        if (trusted != null) {
            return allow(DecisionReason.TRUSTED_NUMBER, trusted.label, whitelistId(trusted))
        }
        return decideByContacts(number, DecisionReason.UNSAVED_STRICT, null, "strict:unsaved")
    }

    private suspend fun decideSmart(
        number: NormalizedNumber.Valid,
        trusted: NumberMatch?,
        rules: SmartRules,
        firewall: FirewallInput
    ): CallDecision {
        val blocked = if (rules.blacklistEnabled) numberRules.findBlocked(number) else null
        val allowed = if (rules.whitelistEnabled) trusted else null

        when (rules.listPriority) {
            ListPriority.BLACKLIST_FIRST -> {
                if (blocked != null) {
                    return block(DecisionReason.BLACKLISTED, blocked.label, blacklistId(blocked))
                }
                if (allowed != null) {
                    return allow(DecisionReason.TRUSTED_NUMBER, allowed.label, whitelistId(allowed))
                }
            }

            ListPriority.WHITELIST_FIRST -> {
                if (allowed != null) {
                    return allow(DecisionReason.TRUSTED_NUMBER, allowed.label, whitelistId(allowed))
                }
                if (blocked != null) {
                    return block(DecisionReason.BLACKLISTED, blocked.label, blacklistId(blocked))
                }
            }
        }

        val firewallRule = FirewallMatcher.firstMatch(number, firewall)
        if (firewallRule != null) {
            return decideByContacts(
                number = number,
                unsavedReason = DecisionReason.FIREWALL_RULE,
                unsavedLabel = firewallRule.name,
                unsavedRuleId = "firewall:${firewallRule.id}"
            )
        }

        if (rules.blockUnknownCallers) {
            return decideByContacts(number, DecisionReason.UNKNOWN_CALLER_SMART, null, "smart:unknown")
        }
        return allow(DecisionReason.SMART_NO_RULE_MATCHED)
    }

    private suspend fun decideByContacts(
        number: NormalizedNumber.Valid,
        unsavedReason: DecisionReason,
        unsavedLabel: String?,
        unsavedRuleId: String?
    ): CallDecision = when (contacts.lookup(number)) {
        is ContactLookupResult.Saved -> allow(DecisionReason.SAVED_CONTACT)
        ContactLookupResult.NotSaved -> block(unsavedReason, unsavedLabel, unsavedRuleId)
        ContactLookupResult.PermissionMissing -> allow(DecisionReason.CONTACTS_PERMISSION_MISSING)
        ContactLookupResult.Failed -> allow(DecisionReason.LOOKUP_ERROR)
    }

    private fun blacklistId(match: NumberMatch) = "blacklist:${match.id}"

    private fun whitelistId(match: NumberMatch) = "whitelist:${match.id}"

    private fun allow(reason: DecisionReason, label: String? = null, ruleId: String? = null) =
        CallDecision(CallAction.ALLOW, reason, label, ruleId)

    private fun block(reason: DecisionReason, label: String? = null, ruleId: String? = null) =
        CallDecision(CallAction.BLOCK, reason, label, ruleId)
}
