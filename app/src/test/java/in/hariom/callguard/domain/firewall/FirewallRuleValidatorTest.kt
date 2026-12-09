package `in`.hariom.callguard.domain.firewall

import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class FirewallRuleValidatorTest {

    private fun draft(
        type: FirewallRuleType,
        value: String = "",
        threshold: Int = 0,
        window: Int = 0
    ) = FirewallDraft(name = "", type = type, value = value, threshold = threshold, windowMinutes = window)

    private fun error(d: FirewallDraft) = FirewallRuleValidator.validate(d)

    @Test
    fun prefix_acceptsInternationalAndLocalForms() {
        assertNull(error(draft(FirewallRuleType.PREFIX, "+91140")))
        assertNull(error(draft(FirewallRuleType.PREFIX, "140")))
        assertNull(error(draft(FirewallRuleType.PREFIX, "+1")))
    }

    @Test
    fun prefix_rejectsEmptyOrTooBroadValues() {
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "")))
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "+")))
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "1")))
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "9+1")))
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "+1234567890123456")))
    }

    @Test
    fun countryCode_mustBeARealCallingCode() {
        assertNull(error(draft(FirewallRuleType.COUNTRY_CODE, "44")))
        assertNull(error(draft(FirewallRuleType.COUNTRY_CODE, "+1")))
        assertNotNull(error(draft(FirewallRuleType.COUNTRY_CODE, "999")))
        assertNotNull(error(draft(FirewallRuleType.COUNTRY_CODE, "")))
        assertNotNull(error(draft(FirewallRuleType.COUNTRY_CODE, "abc")))
    }

    @Test
    fun international_codeIsOptional() {
        assertNull(error(draft(FirewallRuleType.INTERNATIONAL, "")))
        assertNull(error(draft(FirewallRuleType.INTERNATIONAL, "91")))
        assertNotNull(error(draft(FirewallRuleType.INTERNATIONAL, "999")))
    }

    @Test
    fun pattern_cannotMatchEverything() {
        assertNull(error(draft(FirewallRuleType.PATTERN, "+1900*")))
        assertNull(error(draft(FirewallRuleType.PATTERN, "98XXXXX210")))
        assertNotNull(error(draft(FirewallRuleType.PATTERN, "X*")))
        assertNotNull(error(draft(FirewallRuleType.PATTERN, "12*")))
        assertNotNull(error(draft(FirewallRuleType.PATTERN, "9*8")))
        assertNotNull(error(draft(FirewallRuleType.PATTERN, "")))
    }

    @Test
    fun repeatedCaller_limitsAreEnforced() {
        assertNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 3, window = 10)))
        assertNotNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 1, window = 10)))
        assertNotNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 21, window = 10)))
        assertNotNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 3, window = 0)))
        assertNotNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 3, window = 61)))
    }

    @Test
    fun callerIdRules_needNoInput() {
        assertNull(error(draft(FirewallRuleType.HIDDEN_PRIVATE)))
        assertNull(error(draft(FirewallRuleType.HIDDEN_UNAVAILABLE)))
    }
}
