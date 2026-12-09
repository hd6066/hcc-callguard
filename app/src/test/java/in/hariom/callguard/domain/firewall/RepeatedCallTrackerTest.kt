package `in`.hariom.callguard.domain.firewall

import org.junit.Assert.assertEquals
import org.junit.Test

class RepeatedCallTrackerTest {

    @Test
    fun recordsCallsPerNumber() {
        val tracker = RepeatedCallTracker()
        tracker.record("+911", 1_000)
        tracker.record("+922", 2_000)
        assertEquals(listOf(1_000L, 3_000L), tracker.record("+911", 3_000))
        assertEquals(listOf(2_000L, 4_000L), tracker.record("+922", 4_000))
    }

    @Test
    fun forgetsCallsOlderThanAnHour() {
        val tracker = RepeatedCallTracker()
        tracker.record("+911", 0)
        val times = tracker.record("+911", 61 * 60_000L)
        assertEquals(listOf(61 * 60_000L), times)
    }

    @Test
    fun keepsOnlyTheMostRecentCallsPerNumber() {
        val tracker = RepeatedCallTracker()
        var last = emptyList<Long>()
        repeat(60) { last = tracker.record("+911", it * 1_000L) }
        assertEquals(50, last.size)
        assertEquals(59_000L, last.last())
    }
}
