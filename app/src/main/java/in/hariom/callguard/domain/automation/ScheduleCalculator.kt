package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.LocalDate
import java.time.ZonedDateTime

/** One run of a schedule, from [start] up to but not including [end]. */
data class ScheduleWindow(val start: ZonedDateTime, val end: ZonedDateTime)

/**
 * Pure time arithmetic in the phone's own time zone, so a schedule that says 22:00 always means
 * 22:00 on the wall clock. A window whose end is not after its start runs past midnight and
 * belongs to the day it starts on.
 */
object ScheduleCalculator {

    private const val SEARCH_DAYS = 8L

    /** The window of [schedule] that contains [now], or null. Disabled schedules are not skipped here. */
    fun activeWindow(schedule: Schedule, now: ZonedDateTime): ScheduleWindow? {
        for (offset in 0L..1L) {
            val date = now.toLocalDate().minusDays(offset)
            if (date.dayOfWeek !in schedule.days) continue
            val window = windowOn(schedule, date, now)
            if (!now.isBefore(window.start) && now.isBefore(window.end)) return window
        }
        return null
    }

    /** The next time a window of [schedule] begins, strictly after [now]. */
    fun nextStart(schedule: Schedule, now: ZonedDateTime): ZonedDateTime? {
        if (schedule.days.isEmpty()) return null
        for (offset in 0L..SEARCH_DAYS) {
            val date = now.toLocalDate().plusDays(offset)
            if (date.dayOfWeek !in schedule.days) continue
            val start = windowOn(schedule, date, now).start
            if (start.isAfter(now)) return start
        }
        return null
    }

    /** Among the enabled schedules active now: Strict first, then the lowest id. */
    fun pickActive(
        schedules: List<Schedule>,
        resolveMode: (Schedule) -> ProtectionMode,
        now: ZonedDateTime
    ): Pair<Schedule, ScheduleWindow>? = schedules
        .filter { it.enabled }
        .mapNotNull { schedule -> activeWindow(schedule, now)?.let { schedule to it } }
        .sortedWith(
            compareBy<Pair<Schedule, ScheduleWindow>> { resolveMode(it.first) != ProtectionMode.STRICT }
                .thenBy { it.first.id }
        )
        .firstOrNull()

    /** The next moment (epoch millis) at which any enabled schedule starts or ends. */
    fun nextBoundaryMillis(schedules: List<Schedule>, now: ZonedDateTime): Long? =
        schedules.filter { it.enabled }
            .flatMap { schedule ->
                listOfNotNull(
                    activeWindow(schedule, now)?.end,
                    nextStart(schedule, now)
                )
            }
            .minOfOrNull { it.toInstant().toEpochMilli() }

    private fun windowOn(schedule: Schedule, date: LocalDate, reference: ZonedDateTime): ScheduleWindow {
        val zone = reference.zone
        val start = date.atStartOfDay(zone).plusMinutes(schedule.startMinute.toLong())
        val endDate = if (schedule.endMinute > schedule.startMinute) date else date.plusDays(1)
        val end = endDate.atStartOfDay(zone).plusMinutes(schedule.endMinute.toLong())
        return ScheduleWindow(start, end)
    }
}
