package `in`.hariom.callguard.domain.model

/** Snapshot of the settings the screening service needs for one call. */
data class ProtectionState(
    val enabled: Boolean,
    val mode: ProtectionMode,
    val rules: SmartRules,
    val pauseNotified: Boolean
)
