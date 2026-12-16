package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.DayOfWeek

data class Schedule(
    val id: Long,
    val name: String,
    val days: Set<DayOfWeek>,
    val startMinute: Int,
    val endMinute: Int,
    val mode: ProtectionMode,
    val profileId: Long?,
    val enabled: Boolean
)

/** What the user entered in the schedule editor. */
data class ScheduleDraft(
    val name: String,
    val days: Set<DayOfWeek>,
    val startMinute: Int,
    val endMinute: Int,
    val mode: ProtectionMode,
    val profileId: Long?
)

/** Days of the week stored as bits: Monday is bit 0 and Sunday is bit 6. */
object DaysMask {
    fun encode(days: Set<DayOfWeek>): Int = days.fold(0) { mask, day -> mask or (1 shl (day.value - 1)) }

    fun decode(mask: Int): Set<DayOfWeek> =
        DayOfWeek.values().filter { mask and (1 shl (it.value - 1)) != 0 }.toSet()
}
