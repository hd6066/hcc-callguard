package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.ProfileSaveResult
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import `in`.hariom.callguard.domain.repository.ProfileRepository
import `in`.hariom.callguard.domain.repository.ScheduleRepository
import `in`.hariom.callguard.domain.repository.TemporaryExceptionRepository
import java.time.DayOfWeek
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AutomationReconcilerTest {

    private class FakeController(var snapshot: ProtectionSnapshot) : ProtectionController {
        override suspend fun current() = snapshot
        override suspend fun apply(snapshot: ProtectionSnapshot) {
            this.snapshot = snapshot
        }
    }

    private class FakeSchedules(var list: List<Schedule>) : ScheduleRepository {
        override fun observeAll(): Flow<List<Schedule>> = flowOf(list)
        override suspend fun enabledSchedules() = list.filter { it.enabled }
        override suspend fun add(draft: ScheduleDraft) = 0L
        override suspend fun update(id: Long, draft: ScheduleDraft) = Unit
        override suspend fun setEnabled(id: Long, enabled: Boolean) {
            list = list.map { if (it.id == id) it.copy(enabled = enabled) else it }
        }
        override suspend fun delete(id: Long) {
            list = list.filterNot { it.id == id }
        }
    }

    private class FakeProfiles(private val list: List<ProtectionProfile>) : ProfileRepository {
        override fun observeAll(): Flow<List<ProtectionProfile>> = flowOf(list)
        override suspend fun save(name: String, mode: ProtectionMode, rules: SmartRules) = ProfileSaveResult.BlankName
        override suspend fun delete(id: Long) = Unit
    }

    private class FakeStates : AutomationStateRepository {
        val flow = MutableStateFlow(AutomationState())
        override val state: Flow<AutomationState> = flow
        override suspend fun get() = flow.value
        override suspend fun set(state: AutomationState) {
            flow.value = state
        }
    }

    private class FakeExceptions : TemporaryExceptionRepository {
        var cleanedAt: Long? = null
        override fun observeActive(nowMillis: Long) = flowOf(emptyList<TemporaryException>())
        override suspend fun add(rawNumber: String, label: String, durationMillis: Long) = SaveResult.InvalidNumber
        override suspend fun delete(id: Long) = Unit
        override suspend fun deleteExpired(nowMillis: Long) {
            cleanedAt = nowMillis
        }
    }

    private val zone = ZoneId.of("UTC")
    private val allDays = DayOfWeek.values().toSet()
    private val off = ProtectionSnapshot(false, ProtectionMode.SMART, SmartRules())

    /** January 2026: the 5th is a Monday. */
    private fun at(day: Int, hour: Int, minute: Int = 0): Long =
        ZonedDateTime.of(2026, 1, day, hour, minute, 0, 0, zone).toInstant().toEpochMilli()

    private fun night(
        id: Long = 1,
        mode: ProtectionMode = ProtectionMode.STRICT,
        profileId: Long? = null,
        enabled: Boolean = true
    ) = Schedule(id, "Night", allDays, 22 * 60, 6 * 60, mode, profileId, enabled)

    private class Setup(
        val controller: FakeController,
        val schedules: FakeSchedules,
        val states: FakeStates,
        val exceptions: FakeExceptions,
        val reconciler: AutomationReconciler
    )

    private fun setup(
        start: ProtectionSnapshot = off,
        schedules: List<Schedule> = listOf(night()),
        profiles: List<ProtectionProfile> = emptyList()
    ): Setup {
        val controller = FakeController(start)
        val scheduleRepo = FakeSchedules(schedules)
        val states = FakeStates()
        val exceptions = FakeExceptions()
        return Setup(
            controller, scheduleRepo, states, exceptions,
            AutomationReconciler(controller, scheduleRepo, FakeProfiles(profiles), states, exceptions)
        )
    }

    private fun Setup.run(nowMillis: Long) = runBlocking { reconciler.reconcile(nowMillis, zone) }

    @Test
    fun beforeTheWindow_nothingChanges_andTheNextBoundaryIsTheStart() {
        val s = setup()
        val result = s.run(at(5, 12))
        assertEquals(off, s.controller.snapshot)
        assertNull(s.states.flow.value.activeKey)
        assertEquals(at(5, 22), result.nextBoundaryMillis)
    }

    @Test
    fun windowStart_switchesProtectionOn_inTheScheduledMode() {
        val s = setup()
        s.run(at(5, 22, 30))
        assertEquals(true, s.controller.snapshot.enabled)
        assertEquals(ProtectionMode.STRICT, s.controller.snapshot.mode)
        assertEquals("schedule:1", s.states.flow.value.activeKey)
        assertEquals(off, s.states.flow.value.previous)
    }

    @Test
    fun windowEnd_restoresWhatTheUserHadBefore() {
        val s = setup()
        s.run(at(5, 22, 30))
        s.run(at(6, 6, 30))
        assertEquals(off, s.controller.snapshot)
        assertNull(s.states.flow.value.activeKey)
    }

    @Test
    fun windowEnd_restoresAnEarlierOnState() {
        val before = ProtectionSnapshot(true, ProtectionMode.SMART, SmartRules(blockUnknownCallers = true))
        val s = setup(start = before)
        s.run(at(5, 22, 30))
        assertEquals(ProtectionMode.STRICT, s.controller.snapshot.mode)
        s.run(at(6, 6, 30))
        assertEquals(before, s.controller.snapshot)
    }

    @Test
    fun repeatedChecks_insideTheWindow_changeNothingFurther() {
        val s = setup()
        s.run(at(5, 22, 30))
        val afterStart = s.controller.snapshot
        s.run(at(5, 23))
        s.run(at(6, 3))
        assertEquals(afterStart, s.controller.snapshot)
        assertEquals(off, s.states.flow.value.previous)
    }

    @Test
    fun manualOff_duringTheWindow_isNeverOverridden() {
        val s = setup()
        s.run(at(5, 22, 30))
        s.controller.snapshot = s.controller.snapshot.copy(enabled = false)
        s.run(at(5, 23, 30))
        assertFalse(s.controller.snapshot.enabled)
        assertTrue(s.states.flow.value.manualOverride)
        s.run(at(6, 2))
        assertFalse(s.controller.snapshot.enabled)
    }

    @Test
    fun manualChange_duringTheWindow_isKeptAtTheEnd() {
        val s = setup()
        s.run(at(5, 22, 30))
        s.controller.snapshot = s.controller.snapshot.copy(mode = ProtectionMode.SMART)
        s.run(at(5, 23))
        s.run(at(6, 6, 30))
        assertEquals(ProtectionMode.SMART, s.controller.snapshot.mode)
        assertEquals(true, s.controller.snapshot.enabled)
        assertNull(s.states.flow.value.activeKey)
    }

    @Test
    fun manualOff_beforeTheWindow_isOverriddenOnlyByTheConfiguredSchedule() {
        val s = setup(start = off)
        s.run(at(5, 12))
        assertFalse(s.controller.snapshot.enabled)
        s.run(at(5, 22, 5))
        assertTrue(s.controller.snapshot.enabled)
    }

    @Test
    fun disablingTheScheduleMidWindow_restoresThePreviousState() {
        val s = setup()
        s.run(at(5, 23))
        runBlocking { s.schedules.setEnabled(1, false) }
        s.run(at(5, 23, 5))
        assertEquals(off, s.controller.snapshot)
        assertNull(s.states.flow.value.activeKey)
    }

    @Test
    fun deletingTheScheduleMidWindow_restoresThePreviousState() {
        val s = setup()
        s.run(at(5, 23))
        runBlocking { s.schedules.delete(1) }
        s.run(at(5, 23, 5))
        assertEquals(off, s.controller.snapshot)
    }

    @Test
    fun aMissedEndTime_isStillRestoredWhenWeNextLook() {
        val s = setup()
        s.run(at(5, 23))
        // No check happened at 06:00 (for example the phone was off); we look again at noon.
        s.run(at(6, 12))
        assertEquals(off, s.controller.snapshot)
    }

    @Test
    fun aProfile_appliesItsModeAndRules_andTheyAreRestoredAtTheEnd() {
        val profileRules = SmartRules(blockUnknownCallers = true, listPriority = ListPriority.WHITELIST_FIRST)
        val profile = ProtectionProfile(7, "Quiet", ProtectionMode.SMART, profileRules, 0)
        val before = ProtectionSnapshot(false, ProtectionMode.STRICT, SmartRules())
        val s = setup(start = before, schedules = listOf(night(mode = ProtectionMode.STRICT, profileId = 7)), profiles = listOf(profile))
        s.run(at(5, 23))
        assertEquals(ProtectionMode.SMART, s.controller.snapshot.mode)
        assertEquals(profileRules, s.controller.snapshot.rules)
        s.run(at(6, 7))
        assertEquals(before, s.controller.snapshot)
    }

    @Test
    fun aDeletedProfile_fallsBackToTheScheduleMode() {
        val s = setup(schedules = listOf(night(mode = ProtectionMode.STRICT, profileId = 99)))
        s.run(at(5, 23))
        assertEquals(ProtectionMode.STRICT, s.controller.snapshot.mode)
    }

    @Test
    fun temporaryProtection_turnsOnNow_andRestoresWhenTimeIsUp() {
        val s = setup(schedules = emptyList())
        runBlocking { s.reconciler.startTemporary(ProtectionMode.STRICT, 60 * 60_000L, at(5, 12), zone) }
        assertEquals(true, s.controller.snapshot.enabled)
        assertEquals(ProtectionMode.STRICT, s.controller.snapshot.mode)
        s.run(at(5, 12, 30))
        assertEquals(true, s.controller.snapshot.enabled)
        val result = s.run(at(5, 13, 1))
        assertEquals(off, s.controller.snapshot)
        assertNull(s.states.flow.value.temporary)
        assertNull(result.nextBoundaryMillis)
    }

    @Test
    fun cancellingTemporaryProtection_restoresImmediately() {
        val s = setup(schedules = emptyList())
        runBlocking { s.reconciler.startTemporary(ProtectionMode.SMART, 60 * 60_000L, at(5, 12), zone) }
        runBlocking { s.reconciler.cancelTemporary(at(5, 12, 10), zone) }
        assertEquals(off, s.controller.snapshot)
    }

    @Test
    fun expiredTemporaryExceptions_areCleanedUp() {
        val s = setup()
        s.run(at(5, 12))
        assertNotNull(s.exceptions.cleanedAt)
    }
}
