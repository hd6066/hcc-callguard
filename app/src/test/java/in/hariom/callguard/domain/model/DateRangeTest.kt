package `in`.hariom.callguard.domain.model

import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DateRangeTest {

    private val utc = ZoneId.of("UTC")
    private val noon = 1_700_000_000_000L + 12L * 60 * 60 * 1000
    private val day = 24L * 60 * 60 * 1000

    @Test
    fun all_startsAtTheBeginningOfTime() {
        assertEquals(0L, DateRange.ALL.sinceMillis(noon, utc))
    }

    @Test
    fun today_startsAtMidnightOfTheSameDay() {
        val start = DateRange.TODAY.sinceMillis(noon, utc)
        assertEquals(0L, start % day)
        assertTrue(start <= noon && noon - start < day)
    }

    @Test
    fun lastWeekAndMonth_goBackTheRightNumberOfDays() {
        assertEquals(noon - 7 * day, DateRange.LAST_7_DAYS.sinceMillis(noon, utc))
        assertEquals(noon - 30 * day, DateRange.LAST_30_DAYS.sinceMillis(noon, utc))
    }

    @Test
    fun filterIsActiveOnlyWhenSomethingIsSet() {
        assertEquals(false, BlockedCallFilter().isActive)
        assertEquals(true, BlockedCallFilter(query = "x").isActive)
        assertEquals(true, BlockedCallFilter(dateRange = DateRange.TODAY).isActive)
        assertEquals(true, BlockedCallFilter(reasons = setOf(DecisionReason.BLACKLISTED)).isActive)
        assertEquals(true, BlockedCallFilter(number = "+91").isActive)
        assertEquals(false, BlockedCallFilter(newestFirst = false).isActive)
    }
}
