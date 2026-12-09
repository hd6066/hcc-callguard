package `in`.hariom.callguard.domain.model

enum class CallAction {
    ALLOW,
    BLOCK
}

enum class DecisionReason {
    PROTECTION_OFF,
    NOT_INCOMING_CALL,
    HIDDEN_NUMBER,
    INVALID_NUMBER,
    EMERGENCY_NUMBER,
    BLACKLISTED,
    TRUSTED_NUMBER,
    SAVED_CONTACT,
    UNSAVED_STRICT,
    UNKNOWN_CALLER_SMART,
    FIREWALL_RULE,
    FIREWALL_HIDDEN,
    SMART_NO_RULE_MATCHED,
    CONTACTS_PERMISSION_MISSING,
    LOOKUP_ERROR,
    SCREENING_TIMEOUT,
    INTERNAL_ERROR;

    companion object {
        fun fromName(name: String?): DecisionReason =
            entries.firstOrNull { it.name == name } ?: INTERNAL_ERROR
    }
}

/**
 * [ruleLabel] is the name the user sees; [ruleId] is a stable identifier for the rule that
 * decided, such as "blacklist:5", "firewall:2", "strict:unsaved" or "smart:unknown".
 */
data class CallDecision(
    val action: CallAction,
    val reason: DecisionReason,
    val ruleLabel: String? = null,
    val ruleId: String? = null
)
