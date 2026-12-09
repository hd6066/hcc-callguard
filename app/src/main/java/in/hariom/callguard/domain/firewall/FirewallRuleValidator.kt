package `in`.hariom.callguard.domain.firewall

object FirewallRuleValidator {

    const val MIN_THRESHOLD = 2
    const val MAX_THRESHOLD = 20
    const val MIN_WINDOW_MINUTES = 1
    const val MAX_WINDOW_MINUTES = 60

    /** Returns a message for the user, or null when the rule is acceptable. */
    fun validate(draft: FirewallDraft): String? = when (draft.type) {
        FirewallRuleType.PREFIX -> validatePrefix(draft.value)
        FirewallRuleType.COUNTRY_CODE -> validateCountryCode(draft.value, allowBlank = false)
        FirewallRuleType.INTERNATIONAL -> validateCountryCode(draft.value, allowBlank = true)
        FirewallRuleType.PATTERN -> PatternMatcher.validate(draft.value)
        FirewallRuleType.REPEATED_CALLER -> when {
            draft.threshold !in MIN_THRESHOLD..MAX_THRESHOLD ->
                "Calls must be between $MIN_THRESHOLD and $MAX_THRESHOLD."
            draft.windowMinutes !in MIN_WINDOW_MINUTES..MAX_WINDOW_MINUTES ->
                "Minutes must be between $MIN_WINDOW_MINUTES and $MAX_WINDOW_MINUTES."
            else -> null
        }
        FirewallRuleType.HIDDEN_PRIVATE,
        FirewallRuleType.HIDDEN_UNAVAILABLE -> null
    }

    private fun validatePrefix(value: String): String? {
        val prefix = value.filter { it == '+' || it in '0'..'9' }
        val digits = prefix.filter { it in '0'..'9' }
        return when {
            prefix.isEmpty() -> "Enter a prefix, for example +91140 or 140."
            prefix.count { it == '+' } > 1 || (prefix.contains('+') && !prefix.startsWith("+")) ->
                "Use + only at the start."
            digits.isEmpty() || digits.length > 15 -> "A prefix has 1 to 15 digits."
            !prefix.startsWith("+") && digits.length < 2 ->
                "A prefix without + needs at least 2 digits."
            else -> null
        }
    }

    private fun validateCountryCode(value: String, allowBlank: Boolean): String? {
        if (value.isBlank()) {
            return if (allowBlank) null else "Enter a country calling code, for example 1 or 44."
        }
        val code = value.trim().trimStart('+').toIntOrNull()
        return if (code == null || !NumberInfoParser.isKnownCallingCode(code)) {
            "Enter a valid country calling code, for example 1 or 44."
        } else {
            null
        }
    }
}
