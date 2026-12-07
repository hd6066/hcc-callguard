package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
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
        private val trusted: Set<String> = emptySet()
    ) : NumberRuleRepository {
        override suspend fun isBlacklisted(number: NormalizedNumber.Valid) = number.canonical in blocked
        override suspend fun isTrusted(number: NormalizedNumber.Valid) = number.canonical in trusted
        override fun observeTrustedCount(): Flow<Int> = flowOf(trusted.size)
    }

    private val caller = "+919876543210"

    private fun number(raw: String): NormalizedNumber = PhoneNumberNormalizer.normalize(raw)

    private fun decide(
        contacts: FakeContacts,
        rules: FakeRules = FakeRules(),
        number: NormalizedNumber = number(caller),
        enabled: Boolean = true,
        mode: ProtectionMode = ProtectionMode.STRICT,
        incoming: Boolean = true
    ) = runBlocking {
        CallDecisionEngine(contacts, rules).decide(incoming, number, enabled, mode)
    }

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
        val result = decide(contacts, FakeRules(trusted = setOf("+919876543210")))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.TRUSTED_NUMBER, result.reason)
        assertEquals(0, contacts.lookups)
    }

    @Test
    fun blacklistedSavedNumber_isBlocked() {
        val contacts = FakeContacts(ContactLookupResult.Saved("Asha"))
        val result = decide(contacts, FakeRules(blocked = setOf("+919876543210")))
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
    }

    @Test
    fun privateNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), number = NormalizedNumber.Hidden)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.HIDDEN_NUMBER, result.reason)
    }

    @Test
    fun protectionOff_allowsEvenBlacklistedNumbers() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf("+919876543210")),
            enabled = false
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.PROTECTION_OFF, result.reason)
    }

    @Test
    fun strict_missingContactsPermission_pausesInsteadOfBlocking() {
        val result = decide(FakeContacts(ContactLookupResult.PermissionMissing))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.CONTACTS_PERMISSION_MISSING, result.reason)
    }

    @Test
    fun invalidNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), number = NormalizedNumber.Invalid)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.INVALID_NUMBER, result.reason)
    }

    @Test
    fun strict_lookupFailure_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.Failed))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.LOOKUP_ERROR, result.reason)
    }

    @Test
    fun blacklist_beatsTrusted() {
        val rules = FakeRules(blocked = setOf("+919876543210"), trusted = setOf("+919876543210"))
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), rules)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
    }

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
            FakeRules(blocked = setOf("+919876543210")),
            mode = ProtectionMode.SMART
        )
        assertEquals(CallAction.BLOCK, result.action)
    }

    @Test
    fun outgoingCall_isNeverBlocked() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf("+919876543210")),
            incoming = false
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.NOT_INCOMING_CALL, result.reason)
    }
}
