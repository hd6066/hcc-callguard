package `in`.hariom.callguard.domain.firewall

enum class FirewallRuleType {
    PREFIX,
    COUNTRY_CODE,
    INTERNATIONAL,
    PATTERN,
    REPEATED_CALLER,
    HIDDEN_PRIVATE,
    HIDDEN_UNAVAILABLE;

    companion object {
        fun fromName(name: String?): FirewallRuleType =
            entries.firstOrNull { it.name == name } ?: PREFIX
    }
}

/** What Android reports about the caller ID. Many carriers do not report it reliably. */
enum class CallerIdPresentation {
    ALLOWED,
    RESTRICTED,
    UNKNOWN,
    PAYPHONE
}

data class FirewallRule(
    val id: Long,
    val name: String,
    val type: FirewallRuleType,
    val value: String,
    val threshold: Int,
    val windowMinutes: Int,
    val enabled: Boolean,
    val priority: Int,
    val createdAtMillis: Long
)

/** What the user typed in the rule editor, before it is saved. */
data class FirewallDraft(
    val name: String,
    val type: FirewallRuleType,
    val value: String,
    val threshold: Int,
    val windowMinutes: Int
)

/** Everything the engine needs from the firewall for one call. */
data class FirewallInput(
    val rules: List<FirewallRule> = emptyList(),
    val homeRegion: String? = null,
    val presentation: CallerIdPresentation = CallerIdPresentation.ALLOWED,
    val callTimesMillis: List<Long> = emptyList(),
    val nowMillis: Long = 0L
)
