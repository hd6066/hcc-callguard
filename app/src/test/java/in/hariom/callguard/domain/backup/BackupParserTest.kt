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
