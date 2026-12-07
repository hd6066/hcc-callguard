package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import javax.inject.Inject

/**
 * Pure decision logic. Priority:
 * 1. not an incoming call, or protection OFF  -> allow
 * 2. hidden or invalid number                 -> allow (cannot be identified safely)
 * 3. blacklisted                              -> block, even if saved in Contacts
 * 4. trusted                                  -> allow
 * 5. Smart: no rule matched                   -> allow
 *    Strict: saved contact -> allow, unsaved -> block,
 *            Contacts access missing or lookup failure -> allow (protection pauses)
 */
class CallDecisionEngine @Inject constructor(
    private val contacts: ContactLookupRepository,
    private val rules: NumberRuleRepository
) {

    suspend fun decide(
        isIncoming: Boolean,
        number: NormalizedNumber,
        enabled: Boolean,
        mode: ProtectionMode
    ): CallDecision {
        if (!isIncoming) return allow(DecisionReason.NOT_INCOMING_CALL)
        if (!enabled) return allow(DecisionReason.PROTECTION_OFF)

        val valid = when (number) {
            is NormalizedNumber.Valid -> number
            NormalizedNumber.Hidden -> return allow(DecisionReason.HIDDEN_NUMBER)
            NormalizedNumber.Invalid -> return allow(DecisionReason.INVALID_NUMBER)
        }

        if (rules.isBlacklisted(valid)) return block(DecisionReason.BLACKLISTED)
        if (rules.isTrusted(valid)) return allow(DecisionReason.TRUSTED_NUMBER)

        return when (mode) {
            ProtectionMode.SMART -> allow(DecisionReason.SMART_NO_RULE_MATCHED)
            ProtectionMode.STRICT -> decideStrict(valid)
        }
    }

    private suspend fun decideStrict(number: NormalizedNumber.Valid): CallDecision =
        when (contacts.lookup(number)) {
            is ContactLookupResult.Saved -> allow(DecisionReason.SAVED_CONTACT)
            ContactLookupResult.NotSaved -> block(DecisionReason.UNSAVED_STRICT)
            ContactLookupResult.PermissionMissing -> allow(DecisionReason.CONTACTS_PERMISSION_MISSING)
            ContactLookupResult.Failed -> allow(DecisionReason.LOOKUP_ERROR)
        }

    private fun allow(reason: DecisionReason) = CallDecision(CallAction.ALLOW, reason)

    private fun block(reason: DecisionReason) = CallDecision(CallAction.BLOCK, reason)
}
