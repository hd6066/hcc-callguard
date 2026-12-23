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
