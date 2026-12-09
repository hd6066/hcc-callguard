package `in`.hariom.callguard.domain.firewall

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FirewallMatcherTest {

    private fun valid(raw: String) = PhoneNumberNormalizer.normalize(raw) as NormalizedNumber.Valid

    private fun rule(
        type: FirewallRuleType,
        value: String = "",
        threshold: Int = 0,
        window: Int = 0,
        enabled: Boolean = true,
        priority: Int = 1,
        name: String = "r$priority"
    ) = FirewallRule(
        id = priority.toLong(), name = name, type = type, value = value,
        threshold = threshold, windowMinutes = window, enabled = enabled,
        priority = priority, createdAtMillis = 0
    )

    private val inHome = FirewallInput(homeRegion = "IN")

    private fun matches(rule: FirewallRule, number: String, input: FirewallInput = inHome) =
        FirewallMatcher.matches(rule, valid(number), input)

    // ---- country code rule (independent)

    @Test
    fun countryCode_matchesOnlyThatCode() {
        val rule = rule(FirewallRuleType.COUNTRY_CODE, "44")
        assertTrue(matches(rule, "+442071234567"))
        assertFalse(matches(rule, "+919876543210"))
        assertFalse(matches(rule, "+14155550100"))
    }

    @Test
    fun countryCode_acceptsLeadingPlusInTheRule() {
        assertTrue(matches(rule(FirewallRuleType.COUNTRY_CODE, "+1"), "+14155550100"))
    }

    @Test
    fun countryCode_nationalNumbersBelongToTheHomeCountry() {
        assertTrue(matches(rule(FirewallRuleType.COUNTRY_CODE, "91"), "9876543210"))
        assertFalse(matches(rule(FirewallRuleType.COUNTRY_CODE, "44"), "9876543210"))
    }

    // ---- international rule (independent)

    @Test
    fun international_blocksOtherCountriesButNotHome() {
        val rule = rule(FirewallRuleType.INTERNATIONAL)
        assertTrue(matches(rule, "+14155550100"))
        assertTrue(matches(rule, "+442071234567"))
        assertFalse(matches(rule, "+919876543210"))
        assertFalse(matches(rule, "9876543210"))
    }

    @Test
    fun international_withoutAnyHomeCountry_matchesNothing() {
        assertFalse(matches(rule(FirewallRuleType.INTERNATIONAL), "+14155550100", FirewallInput()))
    }

    @Test
    fun international_canUseAnExplicitHomeCode() {
        val rule = rule(FirewallRuleType.INTERNATIONAL, "1")
        assertTrue(matches(rule, "+919876543210", FirewallInput()))
        assertFalse(matches(rule, "+14155550100", FirewallInput()))
    }

    // ---- prefix rule (independent)

    @Test
    fun prefix_withPlus_matchesTheInternationalNumber() {
        val rule = rule(FirewallRuleType.PREFIX, "+91140")
        assertTrue(matches(rule, "+911401234567"))
        assertFalse(matches(rule, "+919876543210"))
    }

    @Test
    fun prefix_withoutPlus_matchesHomeCountryNumbersOnly() {
        val rule = rule(FirewallRuleType.PREFIX, "140")
        assertTrue(matches(rule, "1401234567"))
        assertTrue(matches(rule, "+911401234567"))
        assertFalse(matches(rule, "+921401234567"))
    }

    @Test
    fun prefix_withoutPlus_doesNothingWithoutAHomeCountry() {
        assertFalse(matches(rule(FirewallRuleType.PREFIX, "140"), "1401234567", FirewallInput()))
    }

    @Test
    fun prefix_ignoresFormattingCharacters() {
        assertTrue(matches(rule(FirewallRuleType.PREFIX, "+91 140"), "+911401234567"))
    }

    // ---- pattern rule (independent)

    @Test
    fun pattern_xMatchesAnyDigit() {
        val rule = rule(FirewallRuleType.PATTERN, "98XXXXX210")
        assertTrue(matches(rule, "9876543210"))
        assertFalse(matches(rule, "9976543210"))
        assertFalse(matches(rule, "98765432100"))
    }

    @Test
    fun pattern_trailingStarMatchesAnyEnding() {
        val rule = rule(FirewallRuleType.PATTERN, "+1900*")
        assertTrue(matches(rule, "+19001234567"))
        assertFalse(matches(rule, "+14155550100"))
    }

    @Test
    fun pattern_withPlus_matchesTheFullInternationalNumber() {
        assertTrue(matches(rule(FirewallRuleType.PATTERN, "+9198XXXXX210"), "+919876543210"))
    }

    // ---- repeated caller rule (independent)

    @Test
    fun repeatedCaller_needsEnoughCallsInsideTheWindow() {
        val rule = rule(FirewallRuleType.REPEATED_CALLER, threshold = 3, window = 10)
        val now = 10 * 60_000L
        val three = FirewallInput(callTimesMillis = listOf(now - 9 * 60_000, now - 5 * 60_000, now), nowMillis = now)
        val oneOld = FirewallInput(callTimesMillis = listOf(now - 20 * 60_000, now - 5 * 60_000, now), nowMillis = now)
        assertTrue(matches(rule, "+919876543210", three))
        assertFalse(matches(rule, "+919876543210", oneOld))
    }

    // ---- first match, enable switch and priority

    @Test
    fun disabledRules_areIgnored() {
        val input = FirewallInput(
            rules = listOf(rule(FirewallRuleType.COUNTRY_CODE, "44", enabled = false)),
            homeRegion = "IN"
        )
        assertNull(FirewallMatcher.firstMatch(valid("+442071234567"), input))
    }

    @Test
    fun lowestPriorityValueWins() {
        val input = FirewallInput(
            rules = listOf(
                rule(FirewallRuleType.COUNTRY_CODE, "44", priority = 5, name = "second"),
                rule(FirewallRuleType.PREFIX, "+4420", priority = 2, name = "first")
            ),
            homeRegion = "IN"
        )
        assertEquals("first", FirewallMatcher.firstMatch(valid("+442071234567"), input)?.name)
    }

    @Test
    fun callerIdRules_neverMatchANumber() {
        val input = FirewallInput(
            rules = listOf(
                rule(FirewallRuleType.HIDDEN_PRIVATE),
                rule(FirewallRuleType.HIDDEN_UNAVAILABLE, priority = 2)
            ),
            homeRegion = "IN"
        )
        assertNull(FirewallMatcher.firstMatch(valid("+919876543210"), input))
    }
}
