package `in`.hariom.callguard.domain.model

/** Rules about when Strict mode needs the user's attention. */
object StrictModePolicy {

    /**
     * True only when the requested change makes Strict protection newly active,
     * that is, protection ON together with Strict mode, which was not already the case.
     */
    fun becomesActive(
        wasEnabled: Boolean,
        wasMode: ProtectionMode,
        nowEnabled: Boolean,
        nowMode: ProtectionMode
    ): Boolean {
        val wasStrictActive = wasEnabled && wasMode == ProtectionMode.STRICT
        val nowStrictActive = nowEnabled && nowMode == ProtectionMode.STRICT
        return nowStrictActive && !wasStrictActive
    }

    /**
     * Strict protection is switched on and HCC CALLGUARD is the screening app, but Contacts
     * access is missing. Calls are allowed instead of blocking everyone.
     */
    fun isPausedByMissingContacts(
        enabled: Boolean,
        mode: ProtectionMode,
        readiness: ProtectionReadiness
    ): Boolean = enabled &&
        mode == ProtectionMode.STRICT &&
        readiness.role == ScreeningRoleStatus.HELD &&
        readiness.contacts != ContactsPermissionStatus.GRANTED
}
