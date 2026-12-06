package `in`.hariom.callguard.domain.model

enum class ScreeningRoleStatus {
    /** HCC CALLGUARD is the active call screening app. */
    HELD,

    /** The device offers the role, but another app (or none) holds it. */
    NOT_HELD,

    /** The device does not offer the call screening role at all. */
    UNAVAILABLE
}
