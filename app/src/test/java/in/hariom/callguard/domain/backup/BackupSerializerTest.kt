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
