package `in`.hariom.callguard.domain.analytics

import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.time.temporal.TemporalAdjusters

/**
 * Groups call times into chart bars using the phone's own time zone, so "today" and "this
 * week" mean what they mean to the user. Every bar in the range is present, with a real zero
 * where nothing was blocked.
 */
object AnalyticsCalculator {

    const val DAILY_DAYS = 14
    const val WEEKLY_WEEKS = 8
    const val MONTHLY_MONTHS = 6

    fun percent(part: Int, total: Int): Int =
        if (total <= 0) 0 else Math.round(part * 100f / total)

    /** The earliest moment the chart for [granularity] needs data from. */
    fun chartStartMillis(granularity: ChartGranularity, nowMillis: Long, zone: ZoneId): Long {
        val first = when (granularity) {
            ChartGranularity.DAILY -> firstDay(DAILY_DAYS, nowMillis, zone)
            ChartGranularity.WEEKLY -> firstWeek(nowMillis, zone)
            ChartGranularity.MONTHLY -> firstMonth(nowMillis, zone)
        }
        return first.atStartOfDay(zone).toInstant().toEpochMilli()
    }

    fun buckets(
        timestamps: List<Long>,
        granularity: ChartGranularity,
        nowMillis: Long,
        zone: ZoneId
    ): List<ChartBucket> = when (granularity) {
        ChartGranularity.DAILY -> dailyBuckets(timestamps, DAILY_DAYS, nowMillis, zone)
        ChartGranularity.WEEKLY -> weeklyBuckets(timestamps, nowMillis, zone)
        ChartGranularity.MONTHLY -> monthlyBuckets(timestamps, nowMillis, zone)
    }

    fun dailyStartMillis(days: Int, nowMillis: Long, zone: ZoneId): Long =
        firstDay(days, nowMillis, zone).atStartOfDay(zone).toInstant().toEpochMilli()

    fun dailyBuckets(timestamps: List<Long>, days: Int, nowMillis: Long, zone: ZoneId): List<ChartBucket> {
        val first = firstDay(days, nowMillis, zone)
        val counts = IntArray(days)
        timestamps.forEach { timestamp ->
            val index = ChronoUnit.DAYS.between(first, dateOf(timestamp, zone)).toInt()
            if (index in 0 until days) counts[index]++
        }
        return (0 until days).map { index ->
            val date = first.plusDays(index.toLong())
            ChartBucket(date.dayOfMonth.toString(), startOf(date, zone), counts[index])
        }
    }

    private fun weeklyBuckets(timestamps: List<Long>, nowMillis: Long, zone: ZoneId): List<ChartBucket> {
        val first = firstWeek(nowMillis, zone)
        val counts = IntArray(WEEKLY_WEEKS)
        timestamps.forEach { timestamp ->
            val index = Math.floorDiv(ChronoUnit.DAYS.between(first, dateOf(timestamp, zone)), 7L).toInt()
            if (index in 0 until WEEKLY_WEEKS) counts[index]++
        }
        val format = DateTimeFormatter.ofPattern("d MMM")
        return (0 until WEEKLY_WEEKS).map { index ->
            val date = first.plusWeeks(index.toLong())
            ChartBucket(format.format(date), startOf(date, zone), counts[index])
        }
    }

    private fun monthlyBuckets(timestamps: List<Long>, nowMillis: Long, zone: ZoneId): List<ChartBucket> {
        val first = firstMonth(nowMillis, zone)
        val counts = IntArray(MONTHLY_MONTHS)
        timestamps.forEach { timestamp ->
            val index = ChronoUnit.MONTHS.between(first, dateOf(timestamp, zone).withDayOfMonth(1)).toInt()
            if (index in 0 until MONTHLY_MONTHS) counts[index]++
        }
        val format = DateTimeFormatter.ofPattern("MMM")
        return (0 until MONTHLY_MONTHS).map { index ->
            val date = first.plusMonths(index.toLong())
            ChartBucket(format.format(date), startOf(date, zone), counts[index])
        }
    }

    private fun today(nowMillis: Long, zone: ZoneId): LocalDate = dateOf(nowMillis, zone)

    private fun firstDay(days: Int, nowMillis: Long, zone: ZoneId): LocalDate =
        today(nowMillis, zone).minusDays(days - 1L)

    private fun firstWeek(nowMillis: Long, zone: ZoneId): LocalDate =
        today(nowMillis, zone)
            .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
            .minusWeeks(WEEKLY_WEEKS - 1L)

    private fun firstMonth(nowMillis: Long, zone: ZoneId): LocalDate =
        today(nowMillis, zone).withDayOfMonth(1).minusMonths(MONTHLY_MONTHS - 1L)

    private fun dateOf(millis: Long, zone: ZoneId): LocalDate =
        Instant.ofEpochMilli(millis).atZone(zone).toLocalDate()

    private fun startOf(date: LocalDate, zone: ZoneId): Long =
        date.atStartOfDay(zone).toInstant().toEpochMilli()
}
