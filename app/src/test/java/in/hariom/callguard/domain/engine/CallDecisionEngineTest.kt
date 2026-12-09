package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Test

class CallDecisionEngineTest {

    private class FakeContacts(var result: ContactLookupResult) : ContactLookupRepository {
        var lookups = 0
        override suspend fun lookup(number: NormalizedNumber.Valid): ContactLookupResult {
            lookups++
            return result
        }
    }

    private class FakeRules(
        private val blocked: Set<String> = emptySet(),
        private val trusted: Set<String> = emptySet(),
        private val emergency: Set<String> = emptySet()
    ) : NumberRuleRepository {
        override suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch? =
            if (number.canonical in blocked) NumberMatch(1, "Spammer", false) else null

        override suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch? = when {
            number.canonical in emergency -> NumberMatch(2, "Doctor", true)
            number.canonical in trusted -> NumberMatch(3, "Friend", false)
            else -> null
        }

        override fun observeTrustedCount(): Flow<Int> = flowOf(trusted.size + emergency.size)
    }

    private val caller = "+919876543210"

    private fun number(raw: String): NormalizedNumber = PhoneNumberNormalizer.normalize(raw)

    private fun decide(
        contacts: FakeContacts,
        rules: FakeRules = FakeRules(),
        number: NormalizedNumber = number(caller),
        enabled: Boolean = true,
        mode: ProtectionMode = ProtectionMode.STRICT,
        incoming: Boolean = true,
        smart: SmartRules = SmartRules()
    ) = runBlocking {
        CallDecisionEngine(contacts, rules).decide(incoming, number, enabled, mode, smart)
    }

    // ---- Strict mode

    @Test
    fun strict_savedNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.Saved("Asha")))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.SAVED_CONTACT, result.reason)
    }

    @Test
    fun strict_unsavedNumber_isBlocked() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved))
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.UNSAVED_STRICT, result.reason)
    }

    @Test
    fun strict_whitelistedNumber_isAllowedWithoutContactLookup() {
        val contacts = FakeContacts(ContactLookupResult.NotSaved)
        val result = decide(contacts, FakeRules(trusted = setOf(caller)))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.TRUSTED_NUMBER, result.reason)
        assertEquals("Friend", result.ruleLabel)
        assertEquals(0, contacts.lookups)
    }

    @Test
    fun blacklistedSavedNumber_isBlocked() {
        val contacts = FakeContacts(ContactLookupResult.Saved("Asha"))
        val result = decide(contacts, FakeRules(blocked = setOf(caller)))
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
        assertEquals("Spammer", result.ruleLabel)
    }

    @Test
    fun strict_blacklist_beatsWhitelist() {
        val rules = FakeRules(blocked = setOf(caller), trusted = setOf(caller))
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), rules)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
    }

    @Test
    fun strict_missingContactsPermission_pausesInsteadOfBlocking() {
        val result = decide(FakeContacts(ContactLookupResult.PermissionMissing))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.CONTACTS_PERMISSION_MISSING, result.reason)
    }

    @Test
    fun strict_lookupFailure_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.Failed))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.LOOKUP_ERROR, result.reason)
    }

    // ---- Shared behaviour

    @Test
    fun privateNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), number = NormalizedNumber.Hidden)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.HIDDEN_NUMBER, result.reason)
    }

    @Test
    fun invalidNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), number = NormalizedNumber.Invalid)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.INVALID_NUMBER, result.reason)
    }

    @Test
    fun protectionOff_allowsEvenBlacklistedNumbers() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf(caller)),
            enabled = false
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.PROTECTION_OFF, result.reason)
    }

    @Test
    fun outgoingCall_isNeverBlocked() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf(caller)),
            incoming = false
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.NOT_INCOMING_CALL, result.reason)
    }

    // ---- Emergency numbers

    @Test
    fun emergencyNumber_beatsBlacklist_inStrictMode() {
        val rules = FakeRules(blocked = setOf(caller), emergency = setOf(caller))
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), rules)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.EMERGENCY_NUMBER, result.reason)
    }

    @Test
    fun emergencyNumber_beatsBlacklist_inSmartMode() {
        val rules = FakeRules(blocked = setOf(caller), emergency = setOf(caller))
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), rules, mode = ProtectionMode.SMART)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.EMERGENCY_NUMBER, result.reason)
    }

    // ---- Smart mode

    @Test
    fun smart_noRule_isAllowed_andNeverReadsContacts() {
        val contacts = FakeContacts(ContactLookupResult.NotSaved)
        val result = decide(contacts, mode = ProtectionMode.SMART)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.SMART_NO_RULE_MATCHED, result.reason)
        assertEquals(0, contacts.lookups)
    }

    @Test
    fun smart_blacklistedNumber_isBlocked() {
        val result = decide(
            FakeContacts(ContactLookupResult.Saved("Asha")),
            FakeRules(blocked = setOf(caller)),
            mode = ProtectionMode.SMART
        )
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
    }

    @Test
    fun smart_blacklistToggleOff_letsBlacklistedNumberThrough() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf(caller)),
            mode = ProtectionMode.SMART,
            smart = SmartRules(blacklistEnabled = false)
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.SMART_NO_RULE_MATCHED, result.reason)
    }

    @Test
    fun smart_whitelistToggleOff_ignoresWhitelist() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(trusted = setOf(caller)),
            mode = ProtectionMode.SMART,
            smart = SmartRules(whitelistEnabled = false, blockUnknownCallers = true)
        )
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.UNKNOWN_CALLER_SMART, result.reason)
    }

    @Test
    fun smart_numberOnBothLists_followsThePriority() {
        val rules = FakeRules(blocked = setOf(caller), trusted = setOf(caller))
        val blacklistFirst = decide(
            FakeContacts(ContactLookupResult.NotSaved), rules, mode = ProtectionMode.SMART,
            smart = SmartRules(listPriority = ListPriority.BLACKLIST_FIRST)
        )
        val whitelistFirst = decide(
            FakeContacts(ContactLookupResult.NotSaved), rules, mode = ProtectionMode.SMART,
            smart = SmartRules(listPriority = ListPriority.WHITELIST_FIRST)
        )
        assertEquals(DecisionReason.BLACKLISTED, blacklistFirst.reason)
        assertEquals(DecisionReason.TRUSTED_NUMBER, whitelistFirst.reason)
    }

    @Test
    fun smart_blockUnknown_blocksUnsavedAndAllowsSaved() {
        val smart = SmartRules(blockUnknownCallers = true)
        val unsaved = decide(
            FakeContacts(ContactLookupResult.NotSaved), mode = ProtectionMode.SMART, smart = smart
        )
        val saved = decide(
            FakeContacts(ContactLookupResult.Saved("Asha")), mode = ProtectionMode.SMART, smart = smart
        )
        assertEquals(DecisionReason.UNKNOWN_CALLER_SMART, unsaved.reason)
        assertEquals(CallAction.BLOCK, unsaved.action)
        assertEquals(DecisionReason.SAVED_CONTACT, saved.reason)
    }

    @Test
    fun smart_blockUnknown_withoutContactsPermission_pausesInsteadOfBlocking() {
        val result = decide(
            FakeContacts(ContactLookupResult.PermissionMissing),
            mode = ProtectionMode.SMART,
            smart = SmartRules(blockUnknownCallers = true)
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.CONTACTS_PERMISSION_MISSING, result.reason)
    }
}
