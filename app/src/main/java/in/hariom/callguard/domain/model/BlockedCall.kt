package `in`.hariom.callguard.domain.model

data class BlockedCall(
    val id: Long,
    val timestampMillis: Long,
    val number: String?,
    val reason: DecisionReason,
    val mode: ProtectionMode,
    val ruleLabel: String? = null,
    val ruleId: String? = null,
    val contactName: String? = null
)
