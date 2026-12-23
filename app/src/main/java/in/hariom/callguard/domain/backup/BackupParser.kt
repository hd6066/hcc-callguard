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
