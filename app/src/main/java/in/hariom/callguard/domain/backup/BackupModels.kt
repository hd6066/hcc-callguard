package `in`.hariom.callguard.domain.backup

import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import java.time.DayOfWeek

/** [number] is always in canonical form (digits with an optional leading plus). */
data class BackupNumber(
    val number: String,
    val label: String,
    val emergency: Boolean,
    val createdAtMillis: Long
)

data class BackupFirewallRule(
    val name: String,
    val type: FirewallRuleType,
    val value: String,
    val threshold: Int,
    val windowMinutes: Int,
    val enabled: Boolean
)

/** A schedule refers to its profile by name, because ids differ between installs. */
data class BackupSchedule(
    val name: String,
    val days: Set<DayOfWeek>,
    val startMinute: Int,
    val endMinute: Int,
    val mode: ProtectionMode,
    val profileName: String?,
    val enabled: Boolean
)

data class BackupProfile(
    val name: String,
    val mode: ProtectionMode,
    val rules: SmartRules
)

/** The ON/OFF switch is deliberately not part of a backup. */
data class BackupSettings(
    val protectionMode: ProtectionMode? = null,
    val smartRules: SmartRules? = null
) {
    val isEmpty: Boolean
        get() = protectionMode == null && smartRules == null
}

data class BackupMeta(
    val formatVersion: Int,
    val createdAtMillis: Long,
    val appVersion: String
)

data class BackupData(
    val whitelist: List<BackupNumber> = emptyList(),
    val blacklist: List<BackupNumber> = emptyList(),
    val firewallRules: List<BackupFirewallRule> = emptyList(),
    val schedules: List<BackupSchedule> = emptyList(),
    val profiles: List<BackupProfile> = emptyList(),
    val settings: BackupSettings = BackupSettings(),
    val meta: BackupMeta? = null
)

sealed interface BackupParseResult {
    /** [problems] lists entries that were skipped because they were not valid. */
    data class Success(val data: BackupData, val problems: List<String>) : BackupParseResult

    data class Failure(val message: String) : BackupParseResult
}
