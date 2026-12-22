#!/usr/bin/env bash
# HCC CALLGUARD - fix for the Phase 8 build failure.
# 1) Weekly chart: a call just before the first week was counted in the first bar.
# 2) The weekly and monthly tests had wrong expected values.
# Run from the repo root (~/hcc-callguard).
set -euo pipefail

CALC=app/src/main/java/in/hariom/callguard/domain/analytics/AnalyticsCalculator.kt
TEST=app/src/test/java/in/hariom/callguard/domain/analytics/AnalyticsCalculatorTest.kt

if [ ! -f "$CALC" ] || [ ! -f "$TEST" ]; then
  echo "ERROR: Phase 8 files not found. Run this inside ~/hcc-callguard."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

python3 - "$CALC" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
old = "val index = (ChronoUnit.DAYS.between(first, dateOf(timestamp, zone)) / 7).toInt()"
new = "val index = Math.floorDiv(ChronoUnit.DAYS.between(first, dateOf(timestamp, zone)), 7L).toInt()"
if new in text:
    print("calculator: already fixed")
elif text.count(old) == 1:
    open(path, "w").write(text.replace(old, new))
    print("calculator: fixed")
else:
    sys.exit("ERROR: could not find the line to fix in " + path)
PY

cat > "$TEST" <<'EOF'
package `in`.hariom.callguard.domain.analytics

import java.time.ZoneId
import java.time.ZonedDateTime
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AnalyticsCalculatorTest {

    private val utc = ZoneId.of("UTC")
    private val india = ZoneId.of("Asia/Kolkata")

    /** January 2026: the 5th is a Monday. */
    private fun at(zone: ZoneId, day: Int, hour: Int = 12, minute: Int = 0, month: Int = 1): Long =
        ZonedDateTime.of(2026, month, day, hour, minute, 0, 0, zone).toInstant().toEpochMilli()

    private fun List<ChartBucket>.counts() = map { it.count }

    @Test
    fun percent_roundsAndNeverDividesByZero() {
        assertEquals(0, AnalyticsCalculator.percent(0, 0))
        assertEquals(33, AnalyticsCalculator.percent(1, 3))
        assertEquals(67, AnalyticsCalculator.percent(2, 3))
        assertEquals(100, AnalyticsCalculator.percent(5, 5))
    }

    @Test
    fun noCalls_givesEveryBarAsARealZero() {
        val buckets = AnalyticsCalculator.buckets(emptyList(), ChartGranularity.DAILY, at(utc, 18), utc)
        assertEquals(AnalyticsCalculator.DAILY_DAYS, buckets.size)
        assertTrue(buckets.all { it.count == 0 })
    }

    @Test
    fun daily_endsToday_andCountsEachDay() {
        val now = at(utc, 18)
        val calls = listOf(at(utc, 18, 1), at(utc, 18, 23), at(utc, 17), at(utc, 5))
        val buckets = AnalyticsCalculator.dailyBuckets(calls, 14, now, utc)
        assertEquals(14, buckets.size)
        assertEquals(2, buckets.last().count)
        assertEquals(1, buckets[buckets.size - 2].count)
        assertEquals("18", buckets.last().label)
        assertEquals(4, buckets.sumOf { it.count })
    }

    @Test
    fun daily_ignoresCallsOlderThanTheRange()  {
        val now = at(utc, 18)
        val buckets = AnalyticsCalculator.dailyBuckets(listOf(at(utc, 4)), 14, now, utc)
        assertEquals(0, buckets.sumOf { it.count })
    }

    @Test
    fun daily_usesTheLocalDay_notUtc() {
        // 18:45 UTC on the 5th is 00:15 on the 6th in India (UTC+5:30).
        val timestamp = at(utc, 5, 18, 45)
        val now = at(india, 6, 12)
        val buckets = AnalyticsCalculator.dailyBuckets(listOf(timestamp), 14, now, india)
        assertEquals("6", buckets.last().label)
        assertEquals(1, buckets.last().count)
        assertEquals(0, buckets[buckets.size - 2].count)
    }

    @Test
    fun daily_midnightBelongsToTheNewDay() {
        val now = at(utc, 18)
        val buckets = AnalyticsCalculator.dailyBuckets(listOf(at(utc, 18, 0, 0)), 14, now, utc)
        assertEquals(1, buckets.last().count)
    }

    private fun on(year: Int, month: Int, day: Int, hour: Int = 12, minute: Int = 0): Long =
        ZonedDateTime.of(year, month, day, hour, minute, 0, 0, utc).toInstant().toEpochMilli()

    private fun on(year: Int, month: Int, day: Int, zone: ZoneId = utc): Long =
        ZonedDateTime.of(year, month, day, 12, 0, 0, 0, zone).toInstant().toEpochMilli()

    @Test
    fun weekly_startsOnMonday_andCoversEightWeeks() {
        // Sunday 18 January 2026. Its week began on Monday the 12th; the first of the eight
        // weeks began on Monday 24 November 2025.
        val now = on(2026, 1, 18)
        val calls = listOf(
            on(2026, 1, 12), on(2026, 1, 18),   // this week
            on(2026, 1, 11), on(2026, 1, 5),    // the week before
            on(2025, 12, 29),                   // two weeks before
            on(2025, 11, 23)                    // the Sunday before the first week: not counted
        )
        val buckets = AnalyticsCalculator.buckets(calls, ChartGranularity.WEEKLY, now, utc)
        assertEquals(AnalyticsCalculator.WEEKLY_WEEKS, buckets.size)
        assertEquals(listOf(0, 0, 0, 0, 0, 1, 2, 2), buckets.counts())
        assertEquals(ZonedDateTime.of(2026, 1, 12, 0, 0, 0, 0, utc).toInstant().toEpochMilli(), buckets.last().startMillis)
        assertEquals(ZonedDateTime.of(2025, 11, 24, 0, 0, 0, 0, utc).toInstant().toEpochMilli(), buckets.first().startMillis)
    }

    @Test
    fun monthly_coversSixMonths_andSplitsOnMonthBoundaries() {
        // Six months ending January 2026 start on 1 August 2025.
        val now = on(2026, 1, 18)
        val calls = listOf(
            on(2026, 1, 2),
            on(2025, 12, 31), on(2025, 12, 1),
            on(2025, 8, 1),
            on(2025, 7, 31)                     // before the range: not counted
        )
        val buckets = AnalyticsCalculator.buckets(calls, ChartGranularity.MONTHLY, now, utc)
        assertEquals(AnalyticsCalculator.MONTHLY_MONTHS, buckets.size)
        assertEquals(listOf(1, 0, 0, 0, 2, 1), buckets.counts())
        assertEquals(ZonedDateTime.of(2026, 1, 1, 0, 0, 0, 0, utc).toInstant().toEpochMilli(), buckets.last().startMillis)
    }

    @Test
    fun chartStart_isTheFirstBarsStart() {
        val now = at(utc, 18)
        ChartGranularity.entries.forEach { granularity ->
            val buckets = AnalyticsCalculator.buckets(emptyList(), granularity, now, utc)
            assertEquals(buckets.first().startMillis, AnalyticsCalculator.chartStartMillis(granularity, now, utc))
        }
    }

    @Test
    fun dailyStart_matchesTheFirstOfTheRequestedDays() {
        val now = at(utc, 18)
        assertEquals(at(utc, 12, 0), AnalyticsCalculator.dailyStartMillis(7, now, utc))
    }
}
EOF

echo
echo "Fix applied. Next: commit, push and watch the build."
