package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.DayOfWeek
import java.time.ZoneId
import java.time.ZonedDateTime
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ScheduleCalculatorTest {

    private val zone = ZoneId.of("UTC")

    /** January 2026: the 5th is a Monday. */
    private fun at(day: Int, hour: Int, minute: Int = 0): ZonedDateTime =
        ZonedDateTime.of(2026, 1, day, hour, minute, 0, 0, zone)

    private fun schedule(
        days: Set<DayOfWeek> = DayOfWeek.values().toSet(),
        start: Int = 22 * 60,
        end: Int = 6 * 60,
        mode: ProtectionMode = ProtectionMode.STRICT,
        id: Long = 1,
        enabled: Boolean = true
    ) = Schedule(id, "Night", days, start, end, mode, null, enabled)

    @Test
    fun overnightWindow_isActiveBeforeAndAfterMidnight() {
        val night = schedule()
        assertNotNull(ScheduleCalculator.activeWindow(night, at(5, 23)))
        assertNotNull(ScheduleCalculator.activeWindow(night, at(6, 3)))
        assertNull(ScheduleCalculator.activeWindow(night, at(5, 12)))
    }

    @Test
    fun overnightWindow_endsAtTheEndTime_exactly() {
        val night = schedule()
        assertNotNull(ScheduleCalculator.activeWindow(night, at(6, 5, 59)))
        assertNull(ScheduleCalculator.activeWindow(night, at(6, 6)))
    }

    @Test
    fun overnightWindow_belongsToTheDayItStarted() {
        val mondayOnly = schedule(days = setOf(DayOfWeek.MONDAY))
        assertNotNull(ScheduleCalculator.activeWindow(mondayOnly, at(6, 3)))
        assertNull(ScheduleCalculator.activeWindow(mondayOnly, at(6, 23)))
        assertNull(ScheduleCalculator.activeWindow(mondayOnly, at(5, 3)))
    }

    @Test
    fun daytimeWindow_followsTheSelectedDays() {
        val work = schedule(
            days = setOf(DayOfWeek.MONDAY, DayOfWeek.TUESDAY, DayOfWeek.WEDNESDAY, DayOfWeek.THURSDAY, DayOfWeek.FRIDAY),
            start = 9 * 60, end = 17 * 60
        )
        assertNotNull(ScheduleCalculator.activeWindow(work, at(5, 10)))
        assertNull(ScheduleCalculator.activeWindow(work, at(10, 10)))
        assertNull(ScheduleCalculator.activeWindow(work, at(5, 17)))
    }

    @Test
    fun nextStart_skipsToTheNextSelectedDay() {
        val work = schedule(
            days = setOf(DayOfWeek.MONDAY, DayOfWeek.FRIDAY), start = 9 * 60, end = 17 * 60
        )
        assertEquals(at(9, 9), ScheduleCalculator.nextStart(work, at(5, 18)))
        assertEquals(at(12, 9), ScheduleCalculator.nextStart(work, at(9, 18)))
    }

    @Test
    fun nextStart_isStrictlyAfterNow() {
        val night = schedule()
        assertEquals(at(5, 22), ScheduleCalculator.nextStart(night, at(5, 12)))
        assertEquals(at(6, 22), ScheduleCalculator.nextStart(night, at(5, 22)))
    }

    @Test
    fun noDays_meansNoNextStart() {
        assertNull(ScheduleCalculator.nextStart(schedule(days = emptySet()), at(5, 12)))
    }

    @Test
    fun strictBeatsSmart_whenWindowsOverlap() {
        val smart = schedule(id = 1, mode = ProtectionMode.SMART)
        val strict = schedule(id = 2, mode = ProtectionMode.STRICT)
        val picked = ScheduleCalculator.pickActive(listOf(smart, strict), { it.mode }, at(5, 23))
        assertEquals(2L, picked?.first?.id)
    }

    @Test
    fun disabledSchedules_areNeverPicked() {
        val off = schedule(enabled = false)
        assertNull(ScheduleCalculator.pickActive(listOf(off), { it.mode }, at(5, 23)))
        assertNull(ScheduleCalculator.nextBoundaryMillis(listOf(off), at(5, 23)))
    }

    @Test
    fun nextBoundary_isTheWindowEndWhileActive_andTheStartOtherwise() {
        val night = schedule()
        assertEquals(at(6, 6).toInstant().toEpochMilli(), ScheduleCalculator.nextBoundaryMillis(listOf(night), at(5, 23)))
        assertEquals(at(5, 22).toInstant().toEpochMilli(), ScheduleCalculator.nextBoundaryMillis(listOf(night), at(5, 12)))
    }

    @Test
    fun validator_rejectsBrokenSchedules() {
        val ok = ScheduleDraft("", DayOfWeek.values().toSet(), 600, 700, ProtectionMode.SMART, null)
        assertNull(ScheduleValidator.validate(ok))
        assertTrue(ScheduleValidator.validate(ok.copy(days = emptySet())) != null)
        assertTrue(ScheduleValidator.validate(ok.copy(endMinute = 600)) != null)
        assertTrue(ScheduleValidator.validate(ok.copy(startMinute = -1)) != null)
        assertTrue(ScheduleValidator.validate(ok.copy(endMinute = 1_440)) != null)
    }

    @Test
    fun daysMask_roundTrips() {
        val days = setOf(DayOfWeek.MONDAY, DayOfWeek.SATURDAY, DayOfWeek.SUNDAY)
        assertEquals(days, DaysMask.decode(DaysMask.encode(days)))
        assertEquals(0b1100001, DaysMask.encode(days))
        assertFalse(DaysMask.decode(0).isNotEmpty())
    }

    @Test
    fun describer_namesCommonDaySets() {
        assertEquals("Every day", ScheduleDescriber.days(DayOfWeek.values().toSet()))
        assertEquals("Weekends", ScheduleDescriber.days(setOf(DayOfWeek.SATURDAY, DayOfWeek.SUNDAY)))
        assertEquals("22:05", ScheduleDescriber.formatMinute(22 * 60 + 5))
    }
}
