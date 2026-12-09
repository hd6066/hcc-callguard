package `in`.hariom.callguard.domain.firewall

import `in`.hariom.callguard.domain.model.NormalizedNumber

/**
 * Exact, rule-by-rule matching. Nothing here is fuzzy: a prefix or pattern must match the
 * number's digits as written, and a plus-less prefix or pattern only applies to numbers of
 * the user's own country, so it cannot catch another country's numbers by accident.
 */
object FirewallMatcher {

    /** The enabled number rule with the lowest priority value that matches, or null. */
    fun firstMatch(number: NormalizedNumber.Valid, input: FirewallInput): FirewallRule? {
        val candidates = input.rules
            .filter { it.enabled && it.type.isNumberRule() }
            .sortedBy { it.priority }
        if (candidates.isEmpty()) return null
        val info = NumberInfoParser.parse(number, input.homeRegion)
        return candidates.firstOrNull { matches(it, number, info, input) }
    }

    fun matches(rule: FirewallRule, number: NormalizedNumber.Valid, input: FirewallInput): Boolean =
        matches(rule, number, NumberInfoParser.parse(number, input.homeRegion), input)

    private fun matches(
        rule: FirewallRule,
        number: NormalizedNumber.Valid,
        info: NumberInfo,
        input: FirewallInput
    ): Boolean {
        val homeCode = NumberInfoParser.callingCodeForRegion(input.homeRegion)
        return when (rule.type) {
            FirewallRuleType.PREFIX -> matchesPrefix(rule.value, number, info, homeCode)
            FirewallRuleType.COUNTRY_CODE -> {
                val wanted = parseCode(rule.value)
                wanted != null && info.callingCode == wanted
            }
            FirewallRuleType.INTERNATIONAL -> {
                val home = parseCode(rule.value) ?: homeCode
                val code = info.callingCode
                home != null && code != null && code != home
            }
            FirewallRuleType.PATTERN -> matchesPattern(rule.value, number, info, homeCode)
            FirewallRuleType.REPEATED_CALLER -> {
                val windowMillis = rule.windowMinutes * 60_000L
                rule.threshold > 0 && input.callTimesMillis.count {
                    input.nowMillis - it <= windowMillis
                } >= rule.threshold
            }
            FirewallRuleType.HIDDEN_PRIVATE,
            FirewallRuleType.HIDDEN_UNAVAILABLE -> false
        }
    }

    private fun matchesPrefix(
        rawPrefix: String,
        number: NormalizedNumber.Valid,
        info: NumberInfo,
        homeCode: Int?
    ): Boolean {
        val prefix = rawPrefix.filter { it == '+' || it in '0'..'9' }
        if (prefix.isEmpty() || prefix == "+") return false
        return if (prefix.startsWith("+")) {
            val e164 = internationalDigits(number, info) ?: return false
            e164.startsWith(prefix.substring(1))
        } else {
            val local = domesticDigits(info, homeCode) ?: return false
            local.startsWith(prefix)
        }
    }

    private fun matchesPattern(
        rawPattern: String,
        number: NormalizedNumber.Valid,
        info: NumberInfo,
        homeCode: Int?
    ): Boolean {
        val pattern = rawPattern.trim()
        if (pattern.isEmpty()) return false
        val target = if (pattern.startsWith("+")) {
            internationalDigits(number, info)
        } else {
            domesticDigits(info, homeCode)
        } ?: return false
        return PatternMatcher.matches(pattern.trimStart('+'), target)
    }

    /** Country code plus national number, without the plus. */
    private fun internationalDigits(number: NormalizedNumber.Valid, info: NumberInfo): String? {
        val code = info.callingCode
        val national = info.nationalNumber
        return when {
            code != null && national != null -> "$code$national"
            number.hasPlus -> number.digits
            else -> null
        }
    }

    /** National number, only for numbers of the user's own country. */
    private fun domesticDigits(info: NumberInfo, homeCode: Int?): String? =
        if (homeCode != null && info.callingCode == homeCode) info.nationalNumber else null

    private fun parseCode(value: String): Int? = value.trim().trimStart('+').toIntOrNull()

    private fun FirewallRuleType.isNumberRule(): Boolean =
        this != FirewallRuleType.HIDDEN_PRIVATE && this != FirewallRuleType.HIDDEN_UNAVAILABLE
}
