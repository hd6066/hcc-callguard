package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules

/** The settings automation reads and changes. */
data class ProtectionSnapshot(
    val enabled: Boolean,
    val mode: ProtectionMode,
    val rules: SmartRules
)

/** "Protect me until [untilMillis]". */
data class TemporaryProtection(
    val untilMillis: Long,
    val mode: ProtectionMode
)

/**
 * What automation is doing right now, so it can undo itself correctly.
 * [previous] is what the user had before the window began. [appliedEnabled] and [appliedMode]
 * are what automation set; if the settings later differ, the user changed them and automation
 * leaves them alone ([manualOverride]).
 */
data class AutomationState(
    val activeKey: String? = null,
    val activeName: String = "",
    val activeUntilMillis: Long = 0L,
    val activeMode: ProtectionMode = ProtectionMode.SMART,
    val previous: ProtectionSnapshot? = null,
    val appliedEnabled: Boolean = false,
    val appliedMode: ProtectionMode = ProtectionMode.SMART,
    val appliedRules: Boolean = false,
    val manualOverride: Boolean = false,
    val temporary: TemporaryProtection? = null
)

data class ReconcileResult(val nextBoundaryMillis: Long?)

interface ProtectionController {
    suspend fun current(): ProtectionSnapshot
    suspend fun apply(snapshot: ProtectionSnapshot)
}
