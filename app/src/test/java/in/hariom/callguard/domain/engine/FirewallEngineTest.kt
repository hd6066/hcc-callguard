package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.firewall.CallerIdPresentation
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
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

class FirewallEngineTest {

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

        override fun observeTrustedCount(): Flow<Int> = flowOf(0)
    }

    private val uk = "+442071234567"

    private fun rule(
        type: FirewallRuleType,
        value: String = "",
        name: String = "My rule",
        enabled: Boolean = true,
        priority: Int = 1
    ) = FirewallRule(1, name, type, value, 0, 0, enabled, priority, 0)

    private fun firewall(
        vararg rules: FirewallRule,
        presentation: CallerIdPresentation = CallerIdPresentation.ALLOWED
    ) = FirewallInput(rules = rules.toList(), homeRegion = "IN", presentation = presentation)

    private fun decide(
        contacts: FakeContacts,
        firewall: FirewallInput,
        number: NormalizedNumber = PhoneNumberNormalizer.normalize(uk),
        mode: ProtectionMode = ProtectionMode.SMART,
        rules: FakeRules = FakeRules()
    ) = runBlocking {
        CallDecisionEngine(contacts, rules).decide(
            isIncoming = true, number = number, enabled = true, mode = mode, firewall = firewall
        )
    }

    private val countryRule = rule(FirewallRuleType.COUNTRY_CODE, "44", name = "Block UK")

    @Test
    fun smart_matchingRule_blocksAnUnsavedCaller() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), firewall(countryRule))
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.FIREWALL_RULE, result.reason)
        assertEquals("Block UK", result.ruleLabel)
    }

    @Test
    fun smart_matchingRule_neverBlocksASavedContact() {
        val result = decide(FakeContacts(ContactLookupResult.Saved("Asha")), firewall(countryRule))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.SAVED_CONTACT, result.reason)
    }

    @Test
    fun smart_matchingRule_withoutContactsAccess_pausesInsteadOfBlocking() {
        val result = decide(FakeContacts(ContactLookupResult.PermissionMissing), firewall(countryRule))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.CONTACTS_PERMISSION_MISSING, result.reason)
    }

    @Test
    fun smart_nonMatchingNumber_isNotAffected() {
        val contacts = FakeContacts(ContactLookupResult.NotSaved)
        val result = decide(
            contacts, firewall(countryRule),
            number = PhoneNumberNormalizer.normalize("+919876543210")
        )
        assertEquals(DecisionReason.SMART_NO_RULE_MATCHED, result.reason)
        assertEquals(0, contacts.lookups)
    }

    @Test
    fun smart_disabledRule_doesNothing() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(rule(FirewallRuleType.COUNTRY_CODE, "44", enabled = false))
        )
        assertEquals(DecisionReason.SMART_NO_RULE_MATCHED, result.reason)
    }

    @Test
    fun smart_whitelistedNumber_isNotBlockedByTheFirewall() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved), firewall(countryRule),
            rules = FakeRules(trusted = setOf(uk))
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.TRUSTED_NUMBER, result.reason)
    }

    @Test
    fun smart_emergencyNumber_isNotBlockedByTheFirewall() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved), firewall(countryRule),
            rules = FakeRules(emergency = setOf(uk))
        )
        assertEquals(DecisionReason.EMERGENCY_NUMBER, result.reason)
    }

    @Test
    fun strict_ignoresNumberRules_andStillBlocksUnsavedNumbers() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved), firewall(countryRule),
            mode = ProtectionMode.STRICT
        )
        assertEquals(DecisionReason.UNSAVED_STRICT, result.reason)
    }

    @Test
    fun strict_savedContact_isNeverBlockedByTheFirewall() {
        val result = decide(
            FakeContacts(ContactLookupResult.Saved("Asha")), firewall(countryRule),
            mode = ProtectionMode.STRICT
        )
        assertEquals(CallAction.ALLOW, result.action)
    }

    // ---- caller ID rules

    @Test
    fun privateCaller_isBlockedOnlyWhenTheRuleIsOn() {
        val on = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(rule(FirewallRuleType.HIDDEN_PRIVATE, name = "No private"), presentation = CallerIdPresentation.RESTRICTED),
            number = NormalizedNumber.Hidden
        )
        val off = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(presentation = CallerIdPresentation.RESTRICTED),
            number = NormalizedNumber.Hidden
        )
        assertEquals(DecisionReason.FIREWALL_HIDDEN, on.reason)
        assertEquals(CallAction.BLOCK, on.action)
        assertEquals("No private", on.ruleLabel)
        assertEquals(DecisionReason.HIDDEN_NUMBER, off.reason)
        assertEquals(CallAction.ALLOW, off.action)
    }

    @Test
    fun unavailableCaller_isBlockedOnlyByTheUnavailableRule() {
        val unavailable = rule(FirewallRuleType.HIDDEN_UNAVAILABLE)
        val matching = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(unavailable, presentation = CallerIdPresentation.UNKNOWN),
            number = NormalizedNumber.Hidden
        )
        val privateOnly = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(unavailable, presentation = CallerIdPresentation.RESTRICTED),
            number = NormalizedNumber.Hidden
        )
        assertEquals(CallAction.BLOCK, matching.action)
        assertEquals(CallAction.ALLOW, privateOnly.action)
    }

    @Test
    fun payphone_isNeverBlockedByTheCallerIdRules() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(
                rule(FirewallRuleType.HIDDEN_PRIVATE),
                rule(FirewallRuleType.HIDDEN_UNAVAILABLE, priority = 2),
                presentation = CallerIdPresentation.PAYPHONE
            ),
            number = NormalizedNumber.Hidden
        )
        assertEquals(CallAction.ALLOW, result.action)
    }

    @Test
    fun callerIdRule_alsoAppliesInStrictMode() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(rule(FirewallRuleType.HIDDEN_PRIVATE), presentation = CallerIdPresentation.RESTRICTED),
            number = NormalizedNumber.Hidden,
            mode = ProtectionMode.STRICT
        )
        assertEquals(CallAction.BLOCK, result.action)
    }
}
