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
    BLACKLISTED,
    TRUSTED_NUMBER,
    SAVED_CONTACT,
    UNSAVED_STRICT,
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

data class CallDecision(
    val action: CallAction,
    val reason: DecisionReason
)
