package `in`.hariom.callguard.domain.model

import java.time.Instant
import java.time.ZoneId

enum class DateRange {
    ALL,
    TODAY,
    LAST_7_DAYS,
    LAST_30_DAYS;

    /** Earliest timestamp, in epoch milliseconds, that belongs to this range. */
    fun sinceMillis(nowMillis: Long, zone: ZoneId): Long = when (this) {
        ALL -> 0L
        TODAY -> Instant.ofEpochMilli(nowMillis).atZone(zone).toLocalDate()
            .atStartOfDay(zone).toInstant().toEpochMilli()
        LAST_7_DAYS -> nowMillis - 7L * DAY_MILLIS
        LAST_30_DAYS -> nowMillis - 30L * DAY_MILLIS
    }

    private companion object {
        const val DAY_MILLIS = 24L * 60 * 60 * 1000
    }
}

data class BlockedCallFilter(
    val query: String = "",
    val dateRange: DateRange = DateRange.ALL,
    val reasons: Set<DecisionReason> = emptySet(),
    val number: String? = null,
    val newestFirst: Boolean = true
) {
    val isActive: Boolean
        get() = query.isNotBlank() || dateRange != DateRange.ALL || reasons.isNotEmpty() || number != null
}
