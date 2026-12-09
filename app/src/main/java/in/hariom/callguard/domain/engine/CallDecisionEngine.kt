package `in`.hariom.callguard.domain.engine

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
 * 2. hidden or invalid number                -> allow (cannot be identified safely)
 * 3. emergency number                        -> allow, even if blacklisted
 * 4. Strict: blacklist -> block; whitelist -> allow; saved contact -> allow; else block.
 *    Smart:  the enabled lists in the chosen priority order, then optionally block
 *            callers that are not in Contacts; otherwise allow.
 * Missing Contacts access or a failed lookup never blocks: protection pauses instead.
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
        rules: SmartRules = SmartRules()
    ): CallDecision {
        if (!isIncoming) return allow(DecisionReason.NOT_INCOMING_CALL)
        if (!enabled) return allow(DecisionReason.PROTECTION_OFF)

        val valid = when (number) {
            is NormalizedNumber.Valid -> number
            NormalizedNumber.Hidden -> return allow(DecisionReason.HIDDEN_NUMBER)
            NormalizedNumber.Invalid -> return allow(DecisionReason.INVALID_NUMBER)
        }

        val trusted = numberRules.findTrusted(valid)
        if (trusted != null && trusted.isEmergency) {
            return allow(DecisionReason.EMERGENCY_NUMBER, trusted.label)
        }

        return when (mode) {
            ProtectionMode.STRICT -> decideStrict(valid, trusted)
            ProtectionMode.SMART -> decideSmart(valid, trusted, rules)
        }
    }

    private suspend fun decideStrict(
        number: NormalizedNumber.Valid,
        trusted: NumberMatch?
    ): CallDecision {
        val blocked = numberRules.findBlocked(number)
        if (blocked != null) return block(DecisionReason.BLACKLISTED, blocked.label)
        if (trusted != null) return allow(DecisionReason.TRUSTED_NUMBER, trusted.label)
        return decideByContacts(number, DecisionReason.UNSAVED_STRICT)
    }

    private suspend fun decideSmart(
        number: NormalizedNumber.Valid,
        trusted: NumberMatch?,
        rules: SmartRules
    ): CallDecision {
        val blocked = if (rules.blacklistEnabled) numberRules.findBlocked(number) else null
        val allowed = if (rules.whitelistEnabled) trusted else null

        when (rules.listPriority) {
            ListPriority.BLACKLIST_FIRST -> {
                if (blocked != null) return block(DecisionReason.BLACKLISTED, blocked.label)
                if (allowed != null) return allow(DecisionReason.TRUSTED_NUMBER, allowed.label)
            }

            ListPriority.WHITELIST_FIRST -> {
                if (allowed != null) return allow(DecisionReason.TRUSTED_NUMBER, allowed.label)
                if (blocked != null) return block(DecisionReason.BLACKLISTED, blocked.label)
            }
        }

        if (rules.blockUnknownCallers) {
            return decideByContacts(number, DecisionReason.UNKNOWN_CALLER_SMART)
        }
        return allow(DecisionReason.SMART_NO_RULE_MATCHED)
    }

    private suspend fun decideByContacts(
        number: NormalizedNumber.Valid,
        unsavedReason: DecisionReason
    ): CallDecision = when (contacts.lookup(number)) {
        is ContactLookupResult.Saved -> allow(DecisionReason.SAVED_CONTACT)
        ContactLookupResult.NotSaved -> block(unsavedReason)
        ContactLookupResult.PermissionMissing -> allow(DecisionReason.CONTACTS_PERMISSION_MISSING)
        ContactLookupResult.Failed -> allow(DecisionReason.LOOKUP_ERROR)
    }

    private fun allow(reason: DecisionReason, label: String? = null) =
        CallDecision(CallAction.ALLOW, reason, label)

    private fun block(reason: DecisionReason, label: String? = null) =
        CallDecision(CallAction.BLOCK, reason, label)
}
