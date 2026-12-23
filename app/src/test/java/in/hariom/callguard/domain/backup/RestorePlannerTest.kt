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
