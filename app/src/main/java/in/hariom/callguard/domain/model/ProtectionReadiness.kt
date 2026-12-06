package `in`.hariom.callguard.domain.model

enum class ReadinessLevel {
    /** Everything needed is in place. */
    READY,

    /** Calls can be screened, but a recommended permission is missing. */
    ATTENTION,

    /** Android will not deliver calls to the app yet. */
    NOT_READY
}

data class ProtectionReadiness(
    val contacts: ContactsPermissionStatus,
    val role: ScreeningRoleStatus
) {
    val level: ReadinessLevel
        get() = when {
            role != ScreeningRoleStatus.HELD -> ReadinessLevel.NOT_READY
            contacts != ContactsPermissionStatus.GRANTED -> ReadinessLevel.ATTENTION
            else -> ReadinessLevel.READY
        }
}
