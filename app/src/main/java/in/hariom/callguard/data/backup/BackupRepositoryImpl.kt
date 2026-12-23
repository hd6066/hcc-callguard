package `in`.hariom.callguard.data.backup

import androidx.room.withTransaction
import `in`.hariom.callguard.database.CallGuardDatabase
import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.dao.ProfileDao
import `in`.hariom.callguard.database.dao.ScheduleDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.database.entity.BlockedNumberEntity
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
import `in`.hariom.callguard.database.entity.ProtectionProfileEntity
import `in`.hariom.callguard.database.entity.ScheduleEntity
import `in`.hariom.callguard.database.entity.TrustedNumberEntity
import `in`.hariom.callguard.domain.automation.DaysMask
import `in`.hariom.callguard.domain.automation.ScheduleDescriber
import `in`.hariom.callguard.domain.automation.ScheduleDraft
import `in`.hariom.callguard.domain.backup.BackupData
import `in`.hariom.callguard.domain.backup.BackupFirewallRule
import `in`.hariom.callguard.domain.backup.BackupNumber
import `in`.hariom.callguard.domain.backup.BackupProfile
import `in`.hariom.callguard.domain.backup.BackupSchedule
import `in`.hariom.callguard.domain.backup.BackupSettings
import `in`.hariom.callguard.domain.backup.RestoreMode
import `in`.hariom.callguard.domain.backup.RestorePlan
import `in`.hariom.callguard.domain.firewall.FirewallDescriber
import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.BackupRepository
import `in`.hariom.callguard.domain.repository.RestoreResult
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.first

@Singleton
class BackupRepositoryImpl @Inject constructor(
    private val database: CallGuardDatabase,
    private val trustedDao: TrustedNumberDao,
    private val blockedDao: BlockedNumberDao,
    private val firewallDao: FirewallRuleDao,
    private val scheduleDao: ScheduleDao,
    private val profileDao: ProfileDao,
    private val settings: SettingsRepository,
    private val smartRules: SmartRulesRepository
) : BackupRepository {

    override suspend fun snapshot(): BackupData {
        val profileRows = profileDao.observeAll().first()
        val profileNames = profileRows.associate { it.id to it.name }

        return BackupData(
            whitelist = trustedDao.observeAll().first().map {
                BackupNumber(it.normalizedNumber, it.label.orEmpty(), it.isEmergency, it.createdAtMillis)
            },
            blacklist = blockedDao.observeAll().first().map {
                BackupNumber(it.normalizedNumber, it.label.orEmpty(), false, it.createdAtMillis)
            },
            firewallRules = firewallDao.observeAll().first().map {
                BackupFirewallRule(
                    name = it.name,
                    type = FirewallRuleType.fromName(it.type),
                    value = it.ruleValue,
                    threshold = it.threshold,
                    windowMinutes = it.windowMinutes,
                    enabled = it.enabled
                )
            },
            schedules = scheduleDao.observeAll().first().map {
                BackupSchedule(
                    name = it.name,
                    days = DaysMask.decode(it.daysMask),
                    startMinute = it.startMinute,
                    endMinute = it.endMinute,
                    mode = ProtectionMode.fromName(it.mode),
                    profileName = it.profileId?.let { id -> profileNames[id] },
                    enabled = it.enabled
                )
            },
            profiles = profileRows.map {
                BackupProfile(
                    name = it.name,
                    mode = ProtectionMode.fromName(it.mode),
                    rules = SmartRules(
                        blacklistEnabled = it.blacklistEnabled,
                        whitelistEnabled = it.whitelistEnabled,
                        blockUnknownCallers = it.blockUnknown,
                        listPriority = ListPriority.fromName(it.listPriority)
                    )
                )
            },
            settings = BackupSettings(
                protectionMode = settings.protectionMode.first(),
                smartRules = smartRules.get()
            )
        )
    }

    override suspend fun apply(plan: RestorePlan, settings: BackupSettings?): RestoreResult {
        val now = System.currentTimeMillis()

        database.withTransaction {
            if (plan.mode == RestoreMode.REPLACE) {
                trustedDao.deleteAll()
                blockedDao.deleteAll()
                firewallDao.deleteAll()
                scheduleDao.deleteAll()
                profileDao.deleteAll()
            }

            // Profiles first, so schedules can find them by name.
            val profileIds = profileDao.observeAll().first()
                .associate { it.name.trim().lowercase() to it.id }
                .toMutableMap()
            plan.profiles.toAdd.forEach { profile ->
                val id = profileDao.insert(
                    ProtectionProfileEntity(
                        name = profile.name,
                        mode = profile.mode.name,
                        blacklistEnabled = profile.rules.blacklistEnabled,
                        whitelistEnabled = profile.rules.whitelistEnabled,
                        blockUnknown = profile.rules.blockUnknownCallers,
                        listPriority = profile.rules.listPriority.name,
                        createdAtMillis = now
                    )
                )
                profileIds[profile.name.trim().lowercase()] = id
            }

            plan.whitelist.toAdd.forEach { entry ->
                val number = valid(entry.number) ?: return@forEach
                trustedDao.insert(
                    TrustedNumberEntity(
                        normalizedNumber = number.canonical,
                        matchKey = number.matchKey,
                        label = entry.label.ifBlank { null },
                        createdAtMillis = entry.createdAtMillis.takeIf { it > 0 } ?: now,
                        isEmergency = entry.emergency
                    )
                )
            }

            plan.blacklist.toAdd.forEach { entry ->
                val number = valid(entry.number) ?: return@forEach
                blockedDao.insert(
                    BlockedNumberEntity(
                        normalizedNumber = number.canonical,
                        matchKey = number.matchKey,
                        label = entry.label.ifBlank { null },
                        createdAtMillis = entry.createdAtMillis.takeIf { it > 0 } ?: now
                    )
                )
            }

            // New rules go after the ones already there, in the order of the file.
            var priority = firewallDao.maxPriority()
            plan.firewallRules.toAdd.forEach { rule ->
                priority += 1
                val draft = FirewallDraft(rule.name, rule.type, rule.value, rule.threshold, rule.windowMinutes)
                firewallDao.insert(
                    FirewallRuleEntity(
                        name = rule.name.ifBlank { FirewallDescriber.defaultName(draft) },
                        type = rule.type.name,
                        ruleValue = rule.value,
                        threshold = rule.threshold,
                        windowMinutes = rule.windowMinutes,
                        enabled = rule.enabled,
                        priority = priority,
                        createdAtMillis = now
                    )
                )
            }

            plan.schedules.toAdd.forEach { schedule ->
                val draft = ScheduleDraft(
                    schedule.name, schedule.days, schedule.startMinute, schedule.endMinute,
                    schedule.mode, null
                )
                scheduleDao.insert(
                    ScheduleEntity(
                        name = schedule.name.ifBlank { ScheduleDescriber.defaultName(draft) },
                        daysMask = DaysMask.encode(schedule.days),
                        startMinute = schedule.startMinute,
                        endMinute = schedule.endMinute,
                        mode = schedule.mode.name,
                        profileId = schedule.profileName?.let { profileIds[it.trim().lowercase()] },
                        enabled = schedule.enabled,
                        createdAtMillis = now
                    )
                )
            }
        }

        if (settings != null) {
            settings.protectionMode?.let { this.settings.setProtectionMode(it) }
            settings.smartRules?.let { smartRules.set(it) }
        }

        return RestoreResult(
            added = plan.totalToAdd,
            skippedDuplicates = plan.totalDuplicates,
            removed = plan.totalRemoved
        )
    }

    private fun valid(raw: String): NormalizedNumber.Valid? =
        PhoneNumberNormalizer.normalize(raw) as? NormalizedNumber.Valid
}
