package `in`.hariom.callguard.domain.firewall

object FirewallDescriber {

    fun defaultName(draft: FirewallDraft): String = when (draft.type) {
        FirewallRuleType.PREFIX -> "Prefix ${draft.value.trim()}"
        FirewallRuleType.COUNTRY_CODE -> "Country code +${draft.value.trim().trimStart('+')}"
        FirewallRuleType.INTERNATIONAL -> "International calls"
        FirewallRuleType.PATTERN -> "Pattern ${draft.value.trim()}"
        FirewallRuleType.REPEATED_CALLER ->
            "${draft.threshold} calls in ${draft.windowMinutes} min"
        FirewallRuleType.HIDDEN_PRIVATE -> "Private caller ID"
        FirewallRuleType.HIDDEN_UNAVAILABLE -> "Unavailable caller ID"
    }

    fun describe(rule: FirewallRule): String = when (rule.type) {
        FirewallRuleType.PREFIX ->
            if (rule.value.trim().startsWith("+")) {
                "Numbers that start with ${rule.value.trim()}"
            } else {
                "Numbers from your country that start with ${rule.value.trim()}"
            }
        FirewallRuleType.COUNTRY_CODE ->
            "Numbers with country calling code +${rule.value.trim().trimStart('+')}"
        FirewallRuleType.INTERNATIONAL ->
            if (rule.value.isBlank()) {
                "Numbers with a different country calling code than your own"
            } else {
                "Numbers with a country calling code other than +${rule.value.trim().trimStart('+')}"
            }
        FirewallRuleType.PATTERN -> "Numbers matching ${rule.value.trim()}"
        FirewallRuleType.REPEATED_CALLER ->
            "A number that calls ${rule.threshold} times within ${rule.windowMinutes} minutes"
        FirewallRuleType.HIDDEN_PRIVATE -> "Calls whose caller ID is marked private"
        FirewallRuleType.HIDDEN_UNAVAILABLE -> "Calls with no caller ID available"
    }
}
