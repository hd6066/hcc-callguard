#!/usr/bin/env bash
# HCC CALLGUARD - Phase 9 generator (Backup & Restore).
# Run from the repo root (~/hcc-callguard) after the Phase 8 build has passed.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/domain/analytics" ]; then
  echo "ERROR: Phase 8 files not found. Run phase8.sh first, inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/domain/backup" ]; then
  echo "ERROR: Phase 9 already applied. Not overwriting."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

# ---- Safety gate: the previous work must be pushed and its CI build must have passed.
# Set SKIP_CI_CHECK=1 to bypass (for example when gh is not logged in).
if [ "${SKIP_CI_CHECK:-0}" != "1" ]; then
  if ! command -v gh >/dev/null 2>&1; then
    echo "ERROR: gh not found. Install it or run: SKIP_CI_CHECK=1 bash phase9.sh"; exit 1
  fi
  # The generator scripts you copied into the repo do not count as changes.
  if [ -n "$(git status --porcelain -- . ':(exclude)*.sh')" ]; then
    echo "ERROR: you have uncommitted changes. Commit and push them, wait for a green build, then retry."; exit 1
  fi
  HEAD_SHA="$(git rev-parse HEAD)"
  LAST="$(gh run list --workflow "Android Debug APK" --branch main --limit 1 \
          --json headSha,conclusion -q '.[0] | "\(.headSha) \(.conclusion)"' 2>/dev/null || true)"
  if [ "$LAST" != "$HEAD_SHA success" ]; then
    echo "ERROR: the latest build does not show success for your latest commit."
    echo "  latest commit : $HEAD_SHA"
    echo "  latest CI run : ${LAST:-unknown}"
    echo "Push your latest commit, wait for a green build (gh run watch), then run this again."
    echo "If you are sure, bypass with: SKIP_CI_CHECK=1 bash phase9.sh"
    exit 1
  fi
fi

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

PYREP='
import sys
path = sys.argv[1]
spec = sys.stdin.read()
parts = spec.split("\n@@@@\n")
if len(parts) != 2:
    sys.exit("ERROR: bad replacement spec for " + path)
old = parts[0].strip("\n")
new = parts[1].rstrip("\n")
text = open(path).read()
n = text.count(old)
if n != 1:
    sys.exit("ERROR: expected exactly 1 match in " + path + " but found " + str(n) + " for: " + old[:70])
open(path, "w").write(text.replace(old, new))
'
rep() { python3 -c "$PYREP" "$1"; }

sed -i 's/?.toIntOrNull() ?: 11$/?.toIntOrNull() ?: 12/; s/?: "0.11.0"$/?: "0.12.0"/' app/build.gradle.kts

# ================================================================ EDITS TO EXISTING FILES
# ---- DAOs: delete everything in a table (used only by "Replace" after the user confirms)
rep $B/database/dao/TrustedNumberDao.kt <<'EOF'
    @Query("DELETE FROM trusted_numbers WHERE id = :id")
@@@@
    @Query("DELETE FROM trusted_numbers")
    suspend fun deleteAll()

    @Query("DELETE FROM trusted_numbers WHERE id = :id")
EOF

rep $B/database/dao/BlockedNumberDao.kt <<'EOF'
    @Query("DELETE FROM blocked_numbers WHERE id = :id")
@@@@
    @Query("DELETE FROM blocked_numbers")
    suspend fun deleteAll()

    @Query("DELETE FROM blocked_numbers WHERE id = :id")
EOF

rep $B/database/dao/FirewallRuleDao.kt <<'EOF'
    @Query("DELETE FROM firewall_rules WHERE id = :id")
@@@@
    @Query("DELETE FROM firewall_rules")
    abstract suspend fun deleteAll()

    @Query("DELETE FROM firewall_rules WHERE id = :id")
EOF

rep $B/database/dao/ScheduleDao.kt <<'EOF'
    @Query("DELETE FROM schedules WHERE id = :id")
@@@@
    @Query("DELETE FROM schedules")
    suspend fun deleteAll()

    @Query("DELETE FROM schedules WHERE id = :id")
EOF

rep $B/database/dao/ProfileDao.kt <<'EOF'
    @Query("DELETE FROM protection_profiles WHERE id = :id")
@@@@
    @Query("DELETE FROM protection_profiles")
    suspend fun deleteAll()

    @Query("DELETE FROM protection_profiles WHERE id = :id")
EOF

# ---- DI binding
rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.AnalyticsRepository
@@@@
import `in`.hariom.callguard.data.backup.BackupRepositoryImpl
import `in`.hariom.callguard.domain.repository.AnalyticsRepository
import `in`.hariom.callguard.domain.repository.BackupRepository
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    abstract fun bindAnalyticsRepository(impl: AnalyticsRepositoryImpl): AnalyticsRepository
@@@@
    abstract fun bindAnalyticsRepository(impl: AnalyticsRepositoryImpl): AnalyticsRepository

    @Binds
    @Singleton
    abstract fun bindBackupRepository(impl: BackupRepositoryImpl): BackupRepository
EOF

rep README.md <<'EOF'
section says so. Allowed calls and WhatsApp notifications are not counted. The backup screen
shows an empty state until its phase is built.
@@@@
section says so. Allowed calls and WhatsApp notifications are not counted.
**Phase 9: backup and restore.** Export your whitelist, blacklist, firewall rules, schedules
and profiles (and optionally the protection mode and Smart rules) to a JSON file, and export
the blocked call history as CSV. Import shows a preview first: what is new, what is a
duplicate, and a report of any invalid entries. You choose Merge (adds only what is new) or
Replace (clears the current lists first), and nothing changes until you confirm. Files go
through Android's file picker, so no storage permission is needed. Backups are plain text
and not encrypted, and they contain no keys or passwords.
EOF

rep CHANGELOG.md <<'EOF'
## [0.11.0] - Phase 8
@@@@
## [0.12.0] - Phase 9

### Added
- Backup and Restore screen: export a JSON backup of the whitelist, blacklist, firewall
  rules, schedules, profiles and, optionally, the protection mode and Smart rules.
- Export of the blocked call history as CSV from the same screen.
- Import with validation: bad files are refused with a clear message, and invalid entries
  are skipped and listed in an error report that can be copied.
- Restore preview with counts of new entries and duplicates before anything is changed.
- Merge (adds new entries, keeps yours) or Replace (clears the five lists first); both need
  an explicit confirmation. Settings are restored only if you tick the box.
- Duplicate detection: phone numbers by the same careful matching as calls, rules by type and
  value, schedules by days, times and mode, profiles by name.
- Files are written and read through Android's file picker; no storage permission.
- Unit tests for the file format, validation, round trips and the restore planning.

### Notes
- Backups are not encrypted and the blocked call history is not part of the JSON file.
- Temporary protection, temporary trusted numbers and counters are never backed up.

## [0.11.0] - Phase 8
EOF

# ================================================================ DOMAIN
w $B/domain/backup/BackupModels.kt <<'EOF'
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
EOF

w $B/domain/backup/BackupSerializer.kt <<'EOF'
package `in`.hariom.callguard.domain.backup

import `in`.hariom.callguard.domain.model.SmartRules
import org.json.JSONArray
import org.json.JSONObject

/**
 * Writes a backup as plain, readable JSON. It holds only the user's own lists and rules:
 * no keys, passwords or tokens, and no call history.
 */
object BackupSerializer {

    const val APP_NAME = "HCC CALLGUARD"
    const val FORMAT_VERSION = 1

    fun toJson(data: BackupData, createdAtMillis: Long, appVersion: String): String {
        val root = JSONObject()
        root.put("app", APP_NAME)
        root.put("format", FORMAT_VERSION)
        root.put("createdAt", createdAtMillis)
        root.put("appVersion", appVersion)

        root.put("whitelist", numbers(data.whitelist, withEmergency = true))
        root.put("blacklist", numbers(data.blacklist, withEmergency = false))

        val rules = JSONArray()
        data.firewallRules.forEach { rule ->
            rules.put(
                JSONObject()
                    .put("name", rule.name)
                    .put("type", rule.type.name)
                    .put("value", rule.value)
                    .put("threshold", rule.threshold)
                    .put("windowMinutes", rule.windowMinutes)
                    .put("enabled", rule.enabled)
            )
        }
        root.put("firewallRules", rules)

        val schedules = JSONArray()
        data.schedules.forEach { schedule ->
            val days = JSONArray()
            schedule.days.sortedBy { it.value }.forEach { days.put(it.value) }
            schedules.put(
                JSONObject()
                    .put("name", schedule.name)
                    .put("days", days)
                    .put("startMinute", schedule.startMinute)
                    .put("endMinute", schedule.endMinute)
                    .put("mode", schedule.mode.name)
                    .put("profile", schedule.profileName ?: JSONObject.NULL)
                    .put("enabled", schedule.enabled)
            )
        }
        root.put("schedules", schedules)

        val profiles = JSONArray()
        data.profiles.forEach { profile ->
            profiles.put(
                JSONObject()
                    .put("name", profile.name)
                    .put("mode", profile.mode.name)
                    .put("rules", smartRules(profile.rules))
            )
        }
        root.put("profiles", profiles)

        data.settings.smartRules?.let { root.put("smartRules", smartRules(it)) }
        data.settings.protectionMode?.let { root.put("protectionMode", it.name) }

        return root.toString(2)
    }

    private fun numbers(list: List<BackupNumber>, withEmergency: Boolean): JSONArray {
        val array = JSONArray()
        list.forEach { entry ->
            val item = JSONObject()
                .put("number", entry.number)
                .put("label", entry.label)
                .put("createdAt", entry.createdAtMillis)
            if (withEmergency) item.put("emergency", entry.emergency)
            array.put(item)
        }
        return array
    }

    private fun smartRules(rules: SmartRules): JSONObject = JSONObject()
        .put("blacklistEnabled", rules.blacklistEnabled)
        .put("whitelistEnabled", rules.whitelistEnabled)
        .put("blockUnknownCallers", rules.blockUnknownCallers)
        .put("listPriority", rules.listPriority.name)
}
EOF

w $B/domain/backup/BackupParser.kt <<'EOF'
package `in`.hariom.callguard.domain.backup

import `in`.hariom.callguard.domain.automation.ScheduleDraft
import `in`.hariom.callguard.domain.automation.ScheduleValidator
import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.firewall.FirewallRuleValidator
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import java.time.DayOfWeek
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * Reads a backup file defensively. A file that is not ours, or too new, or too big, is refused
 * as a whole. Inside a good file every entry is checked with the same rules the app applies
 * when you type it in; invalid entries are skipped and listed, never half-imported.
 * Unknown fields are ignored so older apps can read newer files of the same format.
 */
object BackupParser {

    const val MAX_ITEMS_PER_SECTION = 5_000
    private const val MAX_TEXT_LENGTH = 100

    private class Refused(message: String) : Exception(message)

    fun parse(text: String): BackupParseResult {
        val root = try {
            JSONObject(text)
        } catch (error: JSONException) {
            return BackupParseResult.Failure("This file is not a valid backup. It is not readable JSON.")
        }
        if (root.optString("app") != BackupSerializer.APP_NAME) {
            return BackupParseResult.Failure("This file was not created by HCC CALLGUARD.")
        }
        val format = root.optInt("format", 0)
        if (format < 1) return BackupParseResult.Failure("The backup format is missing or invalid.")
        if (format > BackupSerializer.FORMAT_VERSION) {
            return BackupParseResult.Failure(
                "This backup was made by a newer version of the app. Update the app and try again."
            )
        }

        val problems = mutableListOf<String>()
        return try {
            val data = BackupData(
                whitelist = numbers(root, "whitelist", problems, allowEmergency = true),
                blacklist = numbers(root, "blacklist", problems, allowEmergency = false),
                firewallRules = firewallRules(root, problems),
                schedules = schedules(root, problems),
                profiles = profiles(root, problems),
                settings = settings(root, problems),
                meta = BackupMeta(
                    formatVersion = format,
                    createdAtMillis = root.optLong("createdAt", 0L),
                    appVersion = root.optString("appVersion", "")
                )
            )
            BackupParseResult.Success(data, problems)
        } catch (error: Refused) {
            BackupParseResult.Failure(error.message ?: "The backup could not be read.")
        }
    }

    // ---------------------------------------------------------------- sections

    private fun items(root: JSONObject, section: String): List<Pair<Int, JSONObject?>> {
        val array: JSONArray = root.optJSONArray(section) ?: return emptyList()
        if (array.length() > MAX_ITEMS_PER_SECTION) {
            throw Refused("The backup has too many entries in \"$section\" (more than $MAX_ITEMS_PER_SECTION).")
        }
        return (0 until array.length()).map { index -> (index + 1) to array.optJSONObject(index) }
    }

    private fun numbers(
        root: JSONObject,
        section: String,
        problems: MutableList<String>,
        allowEmergency: Boolean
    ): List<BackupNumber> = items(root, section).mapNotNull { (position, item) ->
        val where = "$section #$position"
        if (item == null) {
            problems += "$where: not an entry"
            return@mapNotNull null
        }
        val number = PhoneNumberNormalizer.normalize(item.optString("number", "")) as? NormalizedNumber.Valid
        if (number == null) {
            problems += "$where: not a valid phone number"
            return@mapNotNull null
        }
        val label = item.optString("label", "").trim()
        if (label.length > MAX_TEXT_LENGTH) {
            problems += "$where: the name is longer than $MAX_TEXT_LENGTH characters"
            return@mapNotNull null
        }
        BackupNumber(
            number = number.canonical,
            label = label,
            emergency = allowEmergency && item.optBoolean("emergency", false),
            createdAtMillis = item.optLong("createdAt", 0L)
        )
    }

    private fun firewallRules(root: JSONObject, problems: MutableList<String>): List<BackupFirewallRule> =
        items(root, "firewallRules").mapNotNull { (position, item) ->
            val where = "firewallRules #$position"
            if (item == null) {
                problems += "$where: not an entry"
                return@mapNotNull null
            }
            val type = FirewallRuleType.entries.firstOrNull { it.name == item.optString("type") }
            if (type == null) {
                problems += "$where: unknown rule type"
                return@mapNotNull null
            }
            val name = item.optString("name", "").trim()
            if (name.length > MAX_TEXT_LENGTH) {
                problems += "$where: the name is longer than $MAX_TEXT_LENGTH characters"
                return@mapNotNull null
            }
            val rule = BackupFirewallRule(
                name = name,
                type = type,
                value = item.optString("value", "").trim(),
                threshold = item.optInt("threshold", 0),
                windowMinutes = item.optInt("windowMinutes", 0),
                enabled = item.optBoolean("enabled", true)
            )
            val problem = FirewallRuleValidator.validate(
                FirewallDraft(rule.name, rule.type, rule.value, rule.threshold, rule.windowMinutes)
            )
            if (problem != null) {
                problems += "$where: $problem"
                return@mapNotNull null
            }
            rule
        }

    private fun schedules(root: JSONObject, problems: MutableList<String>): List<BackupSchedule> =
        items(root, "schedules").mapNotNull { (position, item) ->
            val where = "schedules #$position"
            if (item == null) {
                problems += "$where: not an entry"
                return@mapNotNull null
            }
            val mode = ProtectionMode.entries.firstOrNull { it.name == item.optString("mode") }
            if (mode == null) {
                problems += "$where: unknown mode"
                return@mapNotNull null
            }
            val days = parseDays(item.optJSONArray("days"))
            if (days == null) {
                problems += "$where: the days must be numbers from 1 (Monday) to 7 (Sunday)"
                return@mapNotNull null
            }
            val name = item.optString("name", "").trim()
            if (name.length > MAX_TEXT_LENGTH) {
                problems += "$where: the name is longer than $MAX_TEXT_LENGTH characters"
                return@mapNotNull null
            }
            val profileName = if (item.isNull("profile")) null else item.optString("profile").trim().ifBlank { null }
            val schedule = BackupSchedule(
                name = name,
                days = days,
                startMinute = item.optInt("startMinute", -1),
                endMinute = item.optInt("endMinute", -1),
                mode = mode,
                profileName = profileName,
                enabled = item.optBoolean("enabled", true)
            )
            val problem = ScheduleValidator.validate(
                ScheduleDraft(schedule.name, schedule.days, schedule.startMinute, schedule.endMinute, mode, null)
            )
            if (problem != null) {
                problems += "$where: $problem"
                return@mapNotNull null
            }
            schedule
        }

    private fun parseDays(array: JSONArray?): Set<DayOfWeek>? {
        if (array == null) return null
        val days = mutableSetOf<DayOfWeek>()
        for (index in 0 until array.length()) {
            val value = array.optInt(index, -1)
            if (value !in 1..7) return null
            days += DayOfWeek.of(value)
        }
        return days
    }

    private fun profiles(root: JSONObject, problems: MutableList<String>): List<BackupProfile> =
        items(root, "profiles").mapNotNull { (position, item) ->
            val where = "profiles #$position"
            if (item == null) {
                problems += "$where: not an entry"
                return@mapNotNull null
            }
            val name = item.optString("name", "").trim()
            if (name.isEmpty() || name.length > MAX_TEXT_LENGTH) {
                problems += "$where: the name is missing or longer than $MAX_TEXT_LENGTH characters"
                return@mapNotNull null
            }
            val mode = ProtectionMode.entries.firstOrNull { it.name == item.optString("mode") }
            if (mode == null) {
                problems += "$where: unknown mode"
                return@mapNotNull null
            }
            val rules = parseSmartRules(item.optJSONObject("rules"), where, problems)
                ?: return@mapNotNull null
            BackupProfile(name, mode, rules)
        }

    private fun settings(root: JSONObject, problems: MutableList<String>): BackupSettings {
        val modeName = root.optString("protectionMode", "")
        val mode = if (modeName.isEmpty()) {
            null
        } else {
            ProtectionMode.entries.firstOrNull { it.name == modeName }
                ?: run {
                    problems += "protectionMode: unknown mode"
                    null
                }
        }
        val rulesObject = root.optJSONObject("smartRules")
        val rules = if (rulesObject == null) null else parseSmartRules(rulesObject, "smartRules", problems)
        return BackupSettings(mode, rules)
    }

    private fun parseSmartRules(obj: JSONObject?, where: String, problems: MutableList<String>): SmartRules? {
        val defaults = SmartRules()
        if (obj == null) return defaults
        val priorityName = obj.optString("listPriority", defaults.listPriority.name)
        val priority = ListPriority.entries.firstOrNull { it.name == priorityName }
        if (priority == null) {
            problems += "$where: unknown list priority"
            return null
        }
        return SmartRules(
            blacklistEnabled = obj.optBoolean("blacklistEnabled", defaults.blacklistEnabled),
            whitelistEnabled = obj.optBoolean("whitelistEnabled", defaults.whitelistEnabled),
            blockUnknownCallers = obj.optBoolean("blockUnknownCallers", defaults.blockUnknownCallers),
            listPriority = priority
        )
    }
}
EOF

w $B/domain/backup/RestorePlanner.kt <<'EOF'
package `in`.hariom.callguard.domain.backup

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer

enum class RestoreMode {
    /** Adds what is new and keeps everything the user has. */
    MERGE,

    /** Clears the five lists first, then restores the file. */
    REPLACE
}

/** [removed] is how many current entries a Replace would delete from this section. */
data class SectionPlan<T>(val toAdd: List<T>, val duplicates: Int, val removed: Int)

data class RestorePlan(
    val mode: RestoreMode,
    val whitelist: SectionPlan<BackupNumber>,
    val blacklist: SectionPlan<BackupNumber>,
    val firewallRules: SectionPlan<BackupFirewallRule>,
    val schedules: SectionPlan<BackupSchedule>,
    val profiles: SectionPlan<BackupProfile>
) {
    val totalToAdd: Int
        get() = whitelist.toAdd.size + blacklist.toAdd.size + firewallRules.toAdd.size +
            schedules.toAdd.size + profiles.toAdd.size

    val totalDuplicates: Int
        get() = whitelist.duplicates + blacklist.duplicates + firewallRules.duplicates +
            schedules.duplicates + profiles.duplicates

    val totalRemoved: Int
        get() = whitelist.removed + blacklist.removed + firewallRules.removed +
            schedules.removed + profiles.removed
}

/** Works out what a restore would do without touching any data. */
object RestorePlanner {

    fun plan(incoming: BackupData, current: BackupData, mode: RestoreMode): RestorePlan {
        val replace = mode == RestoreMode.REPLACE
        // Replace compares the file only with itself, because the current entries go away first.
        val base = if (replace) BackupData() else current

        return RestorePlan(
            mode = mode,
            whitelist = planNumbers(incoming.whitelist, base.whitelist, removed(replace, current.whitelist.size)),
            blacklist = planNumbers(incoming.blacklist, base.blacklist, removed(replace, current.blacklist.size)),
            firewallRules = planByKey(
                incoming.firewallRules, base.firewallRules, removed(replace, current.firewallRules.size)
            ) { "${it.type.name}|${it.value.trim().lowercase()}|${it.threshold}|${it.windowMinutes}" },
            schedules = planByKey(
                incoming.schedules, base.schedules, removed(replace, current.schedules.size)
            ) {
                val days = it.days.map { day -> day.value }.sorted().joinToString(",")
                "$days|${it.startMinute}|${it.endMinute}|${it.mode.name}|${it.profileName?.trim()?.lowercase().orEmpty()}"
            },
            profiles = planByKey(
                incoming.profiles, base.profiles, removed(replace, current.profiles.size)
            ) { it.name.trim().lowercase() }
        )
    }

    private fun removed(replace: Boolean, currentSize: Int) = if (replace) currentSize else 0

    private fun planNumbers(
        incoming: List<BackupNumber>,
        existing: List<BackupNumber>,
        removed: Int
    ): SectionPlan<BackupNumber> {
        val seen = HashMap<String, MutableList<NormalizedNumber.Valid>>()
        fun remember(number: NormalizedNumber.Valid) {
            seen.getOrPut(number.matchKey) { mutableListOf() }.add(number)
        }
        fun known(number: NormalizedNumber.Valid) =
            seen[number.matchKey].orEmpty().any { PhoneNumberNormalizer.areSameNumber(it, number) }

        existing.forEach { (PhoneNumberNormalizer.normalize(it.number) as? NormalizedNumber.Valid)?.let(::remember) }

        val toAdd = mutableListOf<BackupNumber>()
        var duplicates = 0
        incoming.forEach { entry ->
            val number = PhoneNumberNormalizer.normalize(entry.number) as? NormalizedNumber.Valid
            if (number == null || known(number)) {
                duplicates++
            } else {
                toAdd += entry
                remember(number)
            }
        }
        return SectionPlan(toAdd, duplicates, removed)
    }

    private fun <T> planByKey(
        incoming: List<T>,
        existing: List<T>,
        removed: Int,
        key: (T) -> String
    ): SectionPlan<T> {
        val seen = existing.map(key).toMutableSet()
        val toAdd = mutableListOf<T>()
        var duplicates = 0
        incoming.forEach { entry ->
            if (seen.add(key(entry))) toAdd += entry else duplicates++
        }
        return SectionPlan(toAdd, duplicates, removed)
    }
}
EOF

w $B/domain/repository/BackupRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.backup.BackupData
import `in`.hariom.callguard.domain.backup.BackupSettings
import `in`.hariom.callguard.domain.backup.RestorePlan

data class RestoreResult(val added: Int, val skippedDuplicates: Int, val removed: Int)

interface BackupRepository {
    /** Everything that goes into a backup, as it is right now. */
    suspend fun snapshot(): BackupData

    /**
     * Applies a plan the user has already seen and confirmed. The lists are changed in one
     * database transaction, so a failure leaves them as they were. [settings] is applied
     * only when it is not null.
     */
    suspend fun apply(plan: RestorePlan, settings: BackupSettings?): RestoreResult
}
EOF

# ================================================================ DATA
w $B/data/backup/BackupFileManager.kt <<'EOF'
package `in`.hariom.callguard.data.backup

import android.content.Context
import android.net.Uri
import dagger.hilt.android.qualifiers.ApplicationContext
import java.io.ByteArrayOutputStream
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

sealed interface ReadResult {
    data class Text(val value: String) : ReadResult
    data object TooLarge : ReadResult
    data class Failed(val message: String) : ReadResult
}

/** Reads and writes only the file the user picked in Android's file picker. */
@Singleton
class BackupFileManager @Inject constructor(
    @ApplicationContext private val context: Context
) {

    suspend fun writeText(uri: Uri, text: String): Boolean = withContext(Dispatchers.IO) {
        try {
            val stream = context.contentResolver.openOutputStream(uri, "wt")
                ?: return@withContext false
            stream.bufferedWriter(Charsets.UTF_8).use { it.write(text) }
            true
        } catch (error: IOException) {
            false
        } catch (error: SecurityException) {
            false
        }
    }

    suspend fun readText(uri: Uri, maxBytes: Int): ReadResult = withContext(Dispatchers.IO) {
        try {
            val stream = context.contentResolver.openInputStream(uri)
                ?: return@withContext ReadResult.Failed("The file could not be opened.")
            stream.use { input ->
                val out = ByteArrayOutputStream()
                val buffer = ByteArray(16 * 1024)
                var total = 0
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > maxBytes) return@withContext ReadResult.TooLarge
                    out.write(buffer, 0, read)
                }
                ReadResult.Text(out.toString(Charsets.UTF_8.name()))
            }
        } catch (error: IOException) {
            ReadResult.Failed("The file could not be read.")
        } catch (error: SecurityException) {
            ReadResult.Failed("Android did not allow reading this file.")
        }
    }
}
EOF

w $B/data/backup/BackupRepositoryImpl.kt <<'EOF'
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
EOF

# ================================================================ FEATURE: BACKUP SCREEN
w $B/features/backup/BackupViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.backup

import android.content.Context
import android.net.Uri
import androidx.lifecycle.ViewModel
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.data.backup.BackupFileManager
import `in`.hariom.callguard.data.backup.ReadResult
import `in`.hariom.callguard.data.export.CsvExporter
import `in`.hariom.callguard.domain.backup.BackupData
import `in`.hariom.callguard.domain.backup.BackupMeta
import `in`.hariom.callguard.domain.backup.BackupParseResult
import `in`.hariom.callguard.domain.backup.BackupParser
import `in`.hariom.callguard.domain.backup.BackupSerializer
import `in`.hariom.callguard.domain.backup.RestoreMode
import `in`.hariom.callguard.domain.backup.RestorePlan
import `in`.hariom.callguard.domain.backup.RestorePlanner
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.repository.BackupRepository
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.RestoreResult
import `in`.hariom.callguard.workers.AutomationScheduler
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

/** What the user is looking at before anything is restored. Nothing here has changed any data. */
data class RestorePreview(
    val meta: BackupMeta?,
    val incoming: BackupData,
    val current: BackupData,
    val problems: List<String>,
    val mode: RestoreMode,
    val restoreSettings: Boolean,
    val plan: RestorePlan
)

data class BackupUiState(
    val busy: Boolean = false,
    val preview: RestorePreview? = null
)

@HiltViewModel
class BackupViewModel @Inject constructor(
    @ApplicationContext context: Context,
    private val backups: BackupRepository,
    private val files: BackupFileManager,
    private val blockedCalls: BlockedCallRepository,
    private val csvExporter: CsvExporter,
    private val automation: AutomationScheduler
) : ViewModel() {

    private val _state = MutableStateFlow(BackupUiState())
    val state: StateFlow<BackupUiState> = _state.asStateFlow()

    private val appVersion: String =
        runCatching { context.packageManager.getPackageInfo(context.packageName, 0).versionName }
            .getOrNull() ?: "unknown"

    suspend fun exportBackup(uri: Uri): Boolean = busy {
        val json = BackupSerializer.toJson(backups.snapshot(), System.currentTimeMillis(), appVersion)
        files.writeText(uri, json)
    }

    suspend fun exportHistory(uri: Uri): Boolean = busy {
        csvExporter.write(uri, blockedCalls.getFiltered(BlockedCallFilter()))
    }

    /** Reads and checks a file. Returns a message when it cannot be used, or null when a preview is ready. */
    suspend fun loadBackup(uri: Uri): String? = busy {
        when (val read = files.readText(uri, MAX_FILE_BYTES)) {
            ReadResult.TooLarge -> "This file is too large to be a backup (over 5 MB)."
            is ReadResult.Failed -> read.message
            is ReadResult.Text -> when (val parsed = BackupParser.parse(read.value)) {
                is BackupParseResult.Failure -> parsed.message
                is BackupParseResult.Success -> {
                    val current = backups.snapshot()
                    _state.update {
                        it.copy(preview = buildPreview(parsed.data, current, parsed.problems, RestoreMode.MERGE, false))
                    }
                    null
                }
            }
        }
    }

    fun setMode(mode: RestoreMode) = updatePreview { it.copy(mode = mode) }

    fun setRestoreSettings(restore: Boolean) = updatePreview { it.copy(restoreSettings = restore) }

    fun dismissPreview() {
        _state.update { it.copy(preview = null) }
    }

    /** Applies the previewed plan. Only called after the user has confirmed. */
    suspend fun restore(): RestoreResult? {
        val preview = _state.value.preview ?: return null
        return busy {
            val settings = if (preview.restoreSettings) preview.incoming.settings else null
            val result = backups.apply(preview.plan, settings)
            automation.requestReconcile()
            _state.update { it.copy(preview = null) }
            result
        }
    }

    private fun updatePreview(change: (RestorePreview) -> RestorePreview) {
        _state.update { state ->
            val preview = state.preview ?: return@update state
            val changed = change(preview)
            state.copy(
                preview = buildPreview(
                    changed.incoming, changed.current, changed.problems, changed.mode, changed.restoreSettings
                )
            )
        }
    }

    private fun buildPreview(
        incoming: BackupData,
        current: BackupData,
        problems: List<String>,
        mode: RestoreMode,
        restoreSettings: Boolean
    ) = RestorePreview(
        meta = incoming.meta,
        incoming = incoming,
        current = current,
        problems = problems,
        mode = mode,
        restoreSettings = restoreSettings && !incoming.settings.isEmpty,
        plan = RestorePlanner.plan(incoming, current, mode)
    )

    private suspend fun <T> busy(block: suspend () -> T): T {
        _state.update { it.copy(busy = true) }
        try {
            return block()
        } finally {
            _state.update { it.copy(busy = false) }
        }
    }

    private companion object {
        const val MAX_FILE_BYTES = 5 * 1024 * 1024
    }
}
EOF

w $B/features/backup/BackupRestoreScreen.kt <<'EOF'
package `in`.hariom.callguard.features.backup

import android.content.Context
import android.text.format.DateUtils
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.backup.RestoreMode
import `in`.hariom.callguard.domain.backup.SectionPlan
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import java.time.LocalDate
import kotlinx.coroutines.launch

private fun toast(context: Context, text: String) =
    Toast.makeText(context, text, Toast.LENGTH_LONG).show()

@Composable
fun BackupRestoreScreen(
    onBack: () -> Unit,
    viewModel: BackupViewModel = hiltViewModel()
) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var confirming by remember { mutableStateOf(false) }
    val preview = state.preview

    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                toast(context, if (viewModel.exportBackup(uri)) "Backup saved" else "The backup could not be saved")
            }
        }
    }
    val historyLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/csv")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                toast(context, if (viewModel.exportHistory(uri)) "History exported" else "The export failed")
            }
        }
    }
    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            scope.launch { viewModel.loadBackup(uri)?.let { toast(context, it) } }
        }
    }

    ScreenScaffold(
        title = "Backup & Restore",
        onBack = { if (preview != null) viewModel.dismissPreview() else onBack() }
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            if (state.busy) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    CircularProgressIndicator(modifier = Modifier.size(24.dp))
                    Text("Working...")
                }
            }

            if (preview == null) {
                SectionHeader("Back up")
                PremiumCard(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Text(
                            text = "Saves your whitelist, blacklist, firewall rules, schedules, " +
                                "profiles, protection mode and Smart rules to a file you choose. " +
                                "Blocked call history is not included; export it as CSV instead.",
                            style = MaterialTheme.typography.bodyMedium
                        )
                        Text(
                            text = "The file is plain text and not encrypted. It contains your " +
                                "phone numbers and names, so keep it somewhere private.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Button(
                            onClick = { exportLauncher.launch("hcc-callguard-backup-${LocalDate.now()}.json") },
                            enabled = !state.busy,
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Export backup (JSON)") }
                        OutlinedButton(
                            onClick = { historyLauncher.launch("hcc-callguard-blocked-calls-${LocalDate.now()}.csv") },
                            enabled = !state.busy,
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Export blocked call history (CSV)") }
                    }
                }

                SectionHeader("Restore")
                PremiumCard(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Text(
                            text = "Choose a backup file made by HCC CALLGUARD. You will see what " +
                                "it contains and what would change before anything is restored.",
                            style = MaterialTheme.typography.bodyMedium
                        )
                        Button(
                            onClick = { importLauncher.launch(arrayOf("*/*")) },
                            enabled = !state.busy,
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Choose a backup file") }
                    }
                }
            } else {
                PreviewContent(
                    preview = preview,
                    busy = state.busy,
                    onMode = viewModel::setMode,
                    onRestoreSettings = viewModel::setRestoreSettings,
                    onCancel = viewModel::dismissPreview,
                    onRestore = { confirming = true }
                )
            }
        }
    }

    if (confirming && preview != null) {
        val replace = preview.mode == RestoreMode.REPLACE
        AlertDialog(
            onDismissRequest = { confirming = false },
            title = { Text(if (replace) "Replace your data?" else "Restore this backup?") },
            text = {
                Text(
                    if (replace) {
                        "${preview.plan.totalRemoved} of your current entries are deleted first, " +
                            "then ${preview.plan.totalToAdd} are restored from the file. " +
                            "This cannot be undone."
                    } else {
                        "${preview.plan.totalToAdd} new entries are added. Your current entries " +
                            "are kept and ${preview.plan.totalDuplicates} duplicates are skipped."
                    }
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        confirming = false
                        scope.launch {
                            val result = viewModel.restore()
                            if (result != null) {
                                toast(
                                    context,
                                    "Restored: ${result.added} added, ${result.skippedDuplicates} " +
                                        "duplicates skipped" +
                                        if (result.removed > 0) ", ${result.removed} removed" else ""
                                )
                            }
                        }
                    }
                ) { Text(if (replace) "Replace" else "Restore") }
            },
            dismissButton = { TextButton(onClick = { confirming = false }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun PreviewContent(
    preview: RestorePreview,
    busy: Boolean,
    onMode: (RestoreMode) -> Unit,
    onRestoreSettings: (Boolean) -> Unit,
    onCancel: () -> Unit,
    onRestore: () -> Unit
) {
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val plan = preview.plan
    val replace = preview.mode == RestoreMode.REPLACE

    SectionHeader("Restore preview")
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            val meta = preview.meta
            if (meta != null && meta.createdAtMillis > 0) {
                val created = DateUtils.formatDateTime(
                    context,
                    meta.createdAtMillis,
                    DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_ABBREV_MONTH
                )
                Text(
                    text = "Backup made on $created" +
                        if (meta.appVersion.isNotBlank()) " by version ${meta.appVersion}" else "",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            SectionLine("Whitelist", plan.whitelist, replace)
            SectionLine("Blacklist", plan.blacklist, replace)
            SectionLine("Firewall rules", plan.firewallRules, replace)
            SectionLine("Schedules", plan.schedules, replace)
            SectionLine("Profiles", plan.profiles, replace)
        }
    }

    if (preview.problems.isNotEmpty()) {
        PremiumCard(modifier = Modifier.fillMaxWidth()) {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text(
                    text = "${preview.problems.size} entries are invalid and will be skipped",
                    style = MaterialTheme.typography.titleMedium
                )
                preview.problems.take(MAX_SHOWN_PROBLEMS).forEach {
                    Text(it, style = MaterialTheme.typography.bodyMedium)
                }
                if (preview.problems.size > MAX_SHOWN_PROBLEMS) {
                    Text(
                        text = "and ${preview.problems.size - MAX_SHOWN_PROBLEMS} more",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                OutlinedButton(
                    onClick = {
                        clipboard.setText(AnnotatedString(preview.problems.joinToString("\n")))
                        toast(context, "Error report copied")
                    }
                ) { Text("Copy error report") }
            }
        }
    }

    SectionHeader("How to restore")
    ModeOption(
        title = "Merge",
        description = "Adds what is new and keeps everything you have. Duplicates are skipped.",
        selected = !replace,
        onSelect = { onMode(RestoreMode.MERGE) }
    )
    ModeOption(
        title = "Replace everything",
        description = "Deletes your current whitelist, blacklist, firewall rules, schedules and " +
            "profiles first, then restores the file.",
        selected = replace,
        onSelect = { onMode(RestoreMode.REPLACE) }
    )

    if (!preview.incoming.settings.isEmpty) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .toggleable(
                    value = preview.restoreSettings,
                    role = Role.Checkbox,
                    onValueChange = onRestoreSettings
                ),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Checkbox(checked = preview.restoreSettings, onCheckedChange = null)
            Text(
                text = "Also restore the protection mode and Smart rules from the file. " +
                    "This changes your current settings.",
                style = MaterialTheme.typography.bodyMedium
            )
        }
    }

    val nothingToDo = plan.totalToAdd == 0 && !preview.restoreSettings && !(replace && plan.totalRemoved > 0)
    if (nothingToDo) {
        Text(
            text = "There is nothing new to restore from this file.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }

    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
        OutlinedButton(onClick = onCancel, modifier = Modifier.weight(1f)) { Text("Cancel") }
        Button(
            onClick = onRestore,
            enabled = !busy && !nothingToDo,
            modifier = Modifier.weight(1f)
        ) { Text(if (replace) "Replace..." else "Restore...") }
    }
}

private const val MAX_SHOWN_PROBLEMS = 20

@Composable
private fun SectionLine(name: String, plan: SectionPlan<*>, replace: Boolean) {
    val parts = buildList {
        add("${plan.toAdd.size} new")
        add("${plan.duplicates} duplicates skipped")
        if (replace && plan.removed > 0) add("${plan.removed} current deleted")
    }
    Column {
        Text(name, style = MaterialTheme.typography.titleMedium)
        Text(
            text = parts.joinToString(", "),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}

@Composable
private fun ModeOption(title: String, description: String, selected: Boolean, onSelect: () -> Unit) {
    PremiumCard(
        modifier = Modifier
            .fillMaxWidth()
            .selectable(selected = selected, role = Role.RadioButton, onClick = onSelect),
        borderColor = if (selected) {
            MaterialTheme.colorScheme.primary
        } else {
            MaterialTheme.colorScheme.outline.copy(alpha = 0.25f)
        }
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(title, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = description,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            RadioButton(selected = selected, onClick = null)
        }
    }
}
EOF

# ================================================================ TESTS
w $T/domain/backup/BackupParserTest.kt <<'EOF'
package `in`.hariom.callguard.domain.backup

import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.DayOfWeek
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BackupParserTest {

    private val full = """
        {
          "app": "HCC CALLGUARD", "format": 1, "createdAt": 1700000000000, "appVersion": "0.12.0",
          "futureField": {"ignored": true},
          "whitelist": [{"number": "+91 98765 43210", "label": "Asha", "emergency": true, "createdAt": 5}],
          "blacklist": [{"number": "+14155550100", "label": "Spam", "emergency": true}],
          "firewallRules": [{"name": "UK", "type": "COUNTRY_CODE", "value": "44", "enabled": false}],
          "schedules": [{"name": "Night", "days": [1,2,3,4,5,6,7], "startMinute": 1320, "endMinute": 360,
                         "mode": "STRICT", "profile": "Quiet", "enabled": true}],
          "profiles": [{"name": "Quiet", "mode": "SMART",
                        "rules": {"blockUnknownCallers": true, "listPriority": "WHITELIST_FIRST"}}],
          "smartRules": {"blockUnknownCallers": true},
          "protectionMode": "STRICT"
        }
    """.trimIndent()

    private fun success(text: String) = parse(text) as BackupParseResult.Success

    private fun parse(text: String) = BackupParser.parse(text)

    private fun failure(text: String) = (parse(text) as BackupParseResult.Failure).message

    @Test
    fun aCompleteFile_isReadFully() {
        val result = success(full)
        val data = result.data
        assertTrue(result.problems.isEmpty())

        assertEquals("+919876543210", data.whitelist.single().number)
        assertEquals(true, data.whitelist.single().emergency)
        assertEquals(5L, data.whitelist.single().createdAtMillis)

        // The blacklist has no emergency flag, even if a file claims one.
        assertEquals(false, data.blacklist.single().emergency)

        val rule = data.firewallRules.single()
        assertEquals(FirewallRuleType.COUNTRY_CODE, rule.type)
        assertEquals(false, rule.enabled)

        val schedule = data.schedules.single()
        assertEquals(DayOfWeek.values().toSet(), schedule.days)
        assertEquals("Quiet", schedule.profileName)
        assertEquals(ProtectionMode.STRICT, schedule.mode)

        val profile = data.profiles.single()
        assertEquals(ListPriority.WHITELIST_FIRST, profile.rules.listPriority)
        assertEquals(true, profile.rules.blockUnknownCallers)
        assertEquals(true, profile.rules.blacklistEnabled)

        assertEquals(ProtectionMode.STRICT, data.settings.protectionMode)
        assertEquals(true, data.settings.smartRules?.blockUnknownCallers)
        assertEquals(1, data.meta?.formatVersion)
        assertEquals("0.12.0", data.meta?.appVersion)
    }

    @Test
    fun missingSections_areSimplyEmpty() {
        val data = success("""{"app": "HCC CALLGUARD", "format": 1}""").data
        assertTrue(data.whitelist.isEmpty() && data.schedules.isEmpty() && data.profiles.isEmpty())
        assertTrue(data.settings.isEmpty)
    }

    @Test
    fun filesThatAreNotOurs_areRefused() {
        assertTrue(failure("not json at all").contains("not readable JSON"))
        assertTrue(failure("""{"format": 1}""").contains("not created by HCC CALLGUARD"))
        assertTrue(failure("""{"app": "Other", "format": 1}""").contains("not created by HCC CALLGUARD"))
        assertTrue(failure("""{"app": "HCC CALLGUARD"}""").contains("format"))
    }

    @Test
    fun aNewerFormat_isRefusedWithAClearMessage() {
        assertTrue(failure("""{"app": "HCC CALLGUARD", "format": 2}""").contains("newer version"))
    }

    @Test
    fun tooManyEntries_refuseTheWholeFile() {
        val array = JSONArray()
        repeat(BackupParser.MAX_ITEMS_PER_SECTION + 1) { index ->
            array.put(JSONObject().put("number", "+9198765${(10000 + index)}"))
        }
        val root = JSONObject().put("app", "HCC CALLGUARD").put("format", 1).put("whitelist", array)
        assertTrue(failure(root.toString()).contains("too many entries"))
    }

    @Test
    fun invalidEntries_areSkippedAndReported_validOnesStay() {
        val text = """
            {"app": "HCC CALLGUARD", "format": 1,
             "whitelist": [{"number": "abc"}, {"number": "+442071234567"}, "oops"],
             "firewallRules": [{"type": "NOPE", "value": "1"}, {"type": "PREFIX", "value": "1"},
                               {"type": "COUNTRY_CODE", "value": "44"}],
             "schedules": [{"days": [], "startMinute": 0, "endMinute": 60, "mode": "SMART"},
                           {"days": [8], "startMinute": 0, "endMinute": 60, "mode": "SMART"},
                           {"days": [1], "startMinute": 60, "endMinute": 60, "mode": "SMART"},
                           {"days": [1], "startMinute": 0, "endMinute": 60, "mode": "WRONG"}],
             "profiles": [{"name": "", "mode": "SMART"}, {"name": "Ok", "mode": "STRICT"}],
             "protectionMode": "WRONG"}
        """.trimIndent()
        val result = success(text)

        assertEquals(1, result.data.whitelist.size)
        assertEquals(1, result.data.firewallRules.size)
        assertEquals(0, result.data.schedules.size)
        assertEquals("Ok", result.data.profiles.single().name)
        assertEquals(null, result.data.settings.protectionMode)

        val report = result.problems.joinToString("\n")
        assertTrue(report.contains("whitelist #1"))
        assertTrue(report.contains("whitelist #3"))
        assertTrue(report.contains("firewallRules #1"))
        assertTrue(report.contains("firewallRules #2"))
        assertTrue(report.contains("schedules #1"))
        assertTrue(report.contains("schedules #2"))
        assertTrue(report.contains("schedules #3"))
        assertTrue(report.contains("schedules #4"))
        assertTrue(report.contains("profiles #1"))
        assertTrue(report.contains("protectionMode"))
    }

    @Test
    fun overlongNames_areRejected() {
        val longName = "x".repeat(101)
        val text = """{"app": "HCC CALLGUARD", "format": 1,
            "whitelist": [{"number": "+442071234567", "label": "$longName"}]}"""
        val result = success(text)
        assertTrue(result.data.whitelist.isEmpty())
        assertTrue(result.problems.single().contains("longer than"))
    }
}
EOF

w $T/domain/backup/BackupSerializerTest.kt <<'EOF'
package `in`.hariom.callguard.domain.backup

import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import java.time.DayOfWeek
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BackupSerializerTest {

    private val data = BackupData(
        whitelist = listOf(BackupNumber("+919876543210", "Asha", true, 5L)),
        blacklist = listOf(BackupNumber("+14155550100", "Spam, \"Inc\"", false, 9L)),
        firewallRules = listOf(
            BackupFirewallRule("UK", FirewallRuleType.COUNTRY_CODE, "44", 0, 0, true),
            BackupFirewallRule("Repeats", FirewallRuleType.REPEATED_CALLER, "", 3, 10, false)
        ),
        schedules = listOf(
            BackupSchedule("Night", setOf(DayOfWeek.MONDAY, DayOfWeek.SUNDAY), 1320, 360, ProtectionMode.STRICT, "Quiet", true),
            BackupSchedule("Lunch", setOf(DayOfWeek.FRIDAY), 720, 780, ProtectionMode.SMART, null, false)
        ),
        profiles = listOf(
            BackupProfile("Quiet", ProtectionMode.SMART, SmartRules(false, true, true, ListPriority.WHITELIST_FIRST))
        ),
        settings = BackupSettings(ProtectionMode.STRICT, SmartRules(true, false, true, ListPriority.BLACKLIST_FIRST))
    )

    private fun roundTrip(original: BackupData): BackupData {
        val json = BackupSerializer.toJson(original, createdAtMillis = 42L, appVersion = "1.2.3")
        val parsed = BackupParser.parse(json) as BackupParseResult.Success
        assertTrue(parsed.problems.isEmpty())
        return parsed.data
    }

    @Test
    fun everythingSurvivesAWriteAndRead() {
        assertEquals(data, roundTrip(data).copy(meta = null))
    }

    @Test
    fun metadataIsWritten() {
        val meta = roundTrip(data).meta
        assertEquals(1, meta?.formatVersion)
        assertEquals(42L, meta?.createdAtMillis)
        assertEquals("1.2.3", meta?.appVersion)
    }

    @Test
    fun emptyDataRoundTrips() {
        assertEquals(BackupData(), roundTrip(BackupData()).copy(meta = null))
    }

    @Test
    fun theFileCarriesNoSecretsOrHistory() {
        val json = BackupSerializer.toJson(data, 1L, "1.0")
        listOf("password", "keystore", "token", "blockedCalls", "history").forEach {
            assertFalse("unexpected \"$it\" in backup", json.contains(it, ignoreCase = true))
        }
    }
}
EOF

w $T/domain/backup/RestorePlannerTest.kt <<'EOF'
package `in`.hariom.callguard.domain.backup

import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import java.time.DayOfWeek
import org.junit.Assert.assertEquals
import org.junit.Test

class RestorePlannerTest {

    private fun number(value: String, label: String = "") = BackupNumber(value, label, false, 0L)

    private fun rule(type: FirewallRuleType, value: String, threshold: Int = 0, window: Int = 0) =
        BackupFirewallRule("", type, value, threshold, window, true)

    private fun schedule(profile: String? = null, start: Int = 600) = BackupSchedule(
        "S", setOf(DayOfWeek.MONDAY, DayOfWeek.FRIDAY), start, start + 60, ProtectionMode.STRICT, profile, true
    )

    private fun profile(name: String) = BackupProfile(name, ProtectionMode.SMART, SmartRules())

    private fun plan(incoming: BackupData, current: BackupData, mode: RestoreMode = RestoreMode.MERGE) =
        RestorePlanner.plan(incoming, current, mode)

    @Test
    fun merge_addsOnlyWhatIsNew() {
        val current = BackupData(whitelist = listOf(number("+919876543210")))
        val incoming = BackupData(whitelist = listOf(number("+919876543210"), number("+442071234567")))
        val result = plan(incoming, current)
        assertEquals(listOf("+442071234567"), result.whitelist.toAdd.map { it.number })
        assertEquals(1, result.whitelist.duplicates)
    }

    @Test
    fun numberDuplicates_useTheSameMatchingAsCalls() {
        // The same person written in international and national form.
        val current = BackupData(blacklist = listOf(number("9876543210")))
        val incoming = BackupData(blacklist = listOf(number("+919876543210")))
        assertEquals(1, plan(incoming, current).blacklist.duplicates)
    }

    @Test
    fun differentNumbersWithTheSameEnding_areNotDuplicates() {
        val current = BackupData(whitelist = listOf(number("+919876543210")))
        val incoming = BackupData(whitelist = listOf(number("+14876543210")))
        assertEquals(1, plan(incoming, current).whitelist.toAdd.size)
    }

    @Test
    fun duplicatesInsideTheFile_areCountedOnce() {
        val incoming = BackupData(whitelist = listOf(number("+919876543210"), number("09876543210")))
        val result = plan(incoming, BackupData())
        assertEquals(1, result.whitelist.toAdd.size)
        assertEquals(1, result.whitelist.duplicates)
    }

    @Test
    fun rules_areDuplicatesWhenTypeAndValueMatch() {
        val current = BackupData(firewallRules = listOf(rule(FirewallRuleType.PREFIX, "+91140")))
        val incoming = BackupData(
            firewallRules = listOf(
                rule(FirewallRuleType.PREFIX, " +91140 "),
                rule(FirewallRuleType.PREFIX, "+91141"),
                rule(FirewallRuleType.REPEATED_CALLER, "", 3, 10),
                rule(FirewallRuleType.REPEATED_CALLER, "", 3, 20)
            )
        )
        val result = plan(incoming, current).firewallRules
        assertEquals(1, result.duplicates)
        assertEquals(3, result.toAdd.size)
    }

    @Test
    fun schedules_areDuplicatesWhenDaysTimesModeAndProfileMatch() {
        val current = BackupData(schedules = listOf(schedule(profile = "Quiet")))
        val incoming = BackupData(
            schedules = listOf(schedule(profile = "quiet"), schedule(profile = null), schedule(start = 900))
        )
        val result = plan(incoming, current).schedules
        assertEquals(1, result.duplicates)
        assertEquals(2, result.toAdd.size)
    }

    @Test
    fun profiles_areMatchedByNameIgnoringCase_andNeverOverwritten() {
        val current = BackupData(profiles = listOf(profile("Quiet")))
        val incoming = BackupData(profiles = listOf(profile("QUIET"), profile("Work")))
        val result = plan(incoming, current).profiles
        assertEquals(listOf("Work"), result.toAdd.map { it.name })
        assertEquals(1, result.duplicates)
    }

    @Test
    fun replace_ignoresWhatIsThereNow_andCountsWhatWouldBeDeleted() {
        val current = BackupData(
            whitelist = listOf(number("+919876543210"), number("+442071234567")),
            profiles = listOf(profile("Quiet"))
        )
        val incoming = BackupData(whitelist = listOf(number("+919876543210")), profiles = listOf(profile("Quiet")))
        val result = plan(incoming, current, RestoreMode.REPLACE)
        assertEquals(1, result.whitelist.toAdd.size)
        assertEquals(0, result.whitelist.duplicates)
        assertEquals(2, result.whitelist.removed)
        assertEquals(1, result.profiles.removed)
        assertEquals(3, result.totalRemoved)
    }

    @Test
    fun merge_neverDeletesAnything() {
        val current = BackupData(whitelist = listOf(number("+919876543210")))
        assertEquals(0, plan(BackupData(), current).totalRemoved)
    }

    @Test
    fun totals_addUpAcrossSections() {
        val incoming = BackupData(
            whitelist = listOf(number("+919876543210")),
            blacklist = listOf(number("+14155550100")),
            profiles = listOf(profile("A"))
        )
        val result = plan(incoming, BackupData())
        assertEquals(3, result.totalToAdd)
        assertEquals(0, result.totalDuplicates)
    }
}
EOF

echo
echo "Phase 9 files created. Next: commit, push and watch the build."
