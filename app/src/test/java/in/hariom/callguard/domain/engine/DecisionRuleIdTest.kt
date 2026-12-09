package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.firewall.CallerIdPresentation
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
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
import org.junit.Assert.assertNull
import org.junit.Test

class DecisionRuleIdTest {

    private class FakeContacts(private val result: ContactLookupResult) : ContactLookupRepository {
        override suspend fun lookup(number: NormalizedNumber.Valid) = result
    }

    private class FakeRules(
        private val blocked: Set<String> = emptySet(),
        private val trusted: Set<String> = emptySet()
    ) : NumberRuleRepository {
        override suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch? =
            if (number.canonical in blocked) NumberMatch(5, "Spammer", false) else null

        override suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch? =
            if (number.canonical in trusted) NumberMatch(8, "Friend", false) else null

        override fun observeTrustedCount(): Flow<Int> = flowOf(0)
    }

    private val caller = "+442071234567"

    private fun decide(
        mode: ProtectionMode,
        contacts: ContactLookupResult = ContactLookupResult.NotSaved,
        rules: FakeRules = FakeRules(),
        smart: SmartRules = SmartRules(),
        firewall: FirewallInput = FirewallInput(homeRegion = "IN"),
        number: NormalizedNumber = PhoneNumberNormalizer.normalize(caller)
    ) = runBlocking {
        CallDecisionEngine(FakeContacts(contacts), rules)
            .decide(true, number, true, mode, smart, firewall)
    }

    private fun firewallRule(type: FirewallRuleType, value: String = "") =
        FirewallRule(7, "Rule seven", type, value, 0, 0, true, 1, 0)

    @Test
    fun strictUnsaved_namesTheStrictRule() {
        assertEquals("strict:unsaved", decide(ProtectionMode.STRICT).ruleId)
    }

    @Test
    fun blacklist_namesTheListEntry() {
        val result = decide(ProtectionMode.STRICT, rules = FakeRules(blocked = setOf(caller)))
        assertEquals("blacklist:5", result.ruleId)
        assertEquals("Spammer", result.ruleLabel)
    }

    @Test
    fun whitelist_namesTheListEntry() {
        val result = decide(ProtectionMode.STRICT, rules = FakeRules(trusted = setOf(caller)))
        assertEquals("whitelist:8", result.ruleId)
    }

    @Test
    fun smartUnknownCallers_namesTheSmartRule() {
        val result = decide(ProtectionMode.SMART, smart = SmartRules(blockUnknownCallers = true))
        assertEquals("smart:unknown", result.ruleId)
    }

    @Test
    fun firewallNumberRule_namesTheFirewallRule() {
        val result = decide(
            ProtectionMode.SMART,
            firewall = FirewallInput(
                rules = listOf(firewallRule(FirewallRuleType.COUNTRY_CODE, "44")),
                homeRegion = "IN"
            )
        )
        assertEquals("firewall:7", result.ruleId)
        assertEquals("Rule seven", result.ruleLabel)
    }

    @Test
    fun firewallCallerIdRule_namesTheFirewallRule() {
        val result = decide(
            ProtectionMode.SMART,
            number = NormalizedNumber.Hidden,
            firewall = FirewallInput(
                rules = listOf(firewallRule(FirewallRuleType.HIDDEN_PRIVATE)),
                homeRegion = "IN",
                presentation = CallerIdPresentation.RESTRICTED
            )
        )
        assertEquals("firewall:7", result.ruleId)
    }

    @Test
    fun decisionsWithoutARule_haveNoRuleId() {
        assertNull(decide(ProtectionMode.SMART).ruleId)
    }
}
