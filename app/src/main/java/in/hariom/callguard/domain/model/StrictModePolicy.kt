package `in`.hariom.callguard.domain.model

/** Decides when the user must confirm Strict mode before it takes effect. */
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
}
