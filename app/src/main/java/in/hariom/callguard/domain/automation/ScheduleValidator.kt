package `in`.hariom.callguard.domain.automation

import java.time.DayOfWeek
import java.time.format.TextStyle
import java.util.Locale

object ScheduleValidator {

    const val MINUTES_PER_DAY = 24 * 60

    /** Returns a message for the user, or null when the schedule is acceptable. */
    fun validate(draft: ScheduleDraft): String? = when {
        draft.days.isEmpty() -> "Choose at least one day."
        draft.startMinute !in 0 until MINUTES_PER_DAY ||
            draft.endMinute !in 0 until MINUTES_PER_DAY -> "Choose a valid start and end time."
        draft.startMinute == draft.endMinute -> "The start and end time must be different."
        else -> null
    }
}

object ScheduleDescriber {

    private val WEEKDAYS = setOf(
        DayOfWeek.MONDAY, DayOfWeek.TUESDAY, DayOfWeek.WEDNESDAY, DayOfWeek.THURSDAY, DayOfWeek.FRIDAY
    )
    private val WEEKEND = setOf(DayOfWeek.SATURDAY, DayOfWeek.SUNDAY)

    fun formatMinute(minute: Int): String = "%02d:%02d".format(minute / 60, minute % 60)

    fun days(days: Set<DayOfWeek>, locale: Locale = Locale.getDefault()): String = when {
        days.size == 7 -> "Every day"
        days == WEEKDAYS -> "Weekdays"
        days == WEEKEND -> "Weekends"
        else -> days.sortedBy { it.value }.joinToString(", ") { it.getDisplayName(TextStyle.SHORT, locale) }
    }

    fun defaultName(draft: ScheduleDraft): String =
        "${days(draft.days)} ${formatMinute(draft.startMinute)}-${formatMinute(draft.endMinute)}"
}
