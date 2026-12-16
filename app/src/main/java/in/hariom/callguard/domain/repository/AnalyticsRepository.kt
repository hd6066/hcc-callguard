package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.analytics.ModeCount
import `in`.hariom.callguard.domain.analytics.ReasonCount
import `in`.hariom.callguard.domain.analytics.TopNumber
import kotlinx.coroutines.flow.Flow

/** Read-only statistics over the blocked calls stored on this device. */
interface AnalyticsRepository {
    fun observeTotal(): Flow<Int>
    fun observeSince(sinceMillis: Long): Flow<Int>
    fun observeReasonCounts(sinceMillis: Long): Flow<List<ReasonCount>>
    fun observeModeCounts(sinceMillis: Long): Flow<List<ModeCount>>
    fun observeHiddenCount(sinceMillis: Long): Flow<Int>
    fun observeTopNumbers(sinceMillis: Long, limit: Int): Flow<List<TopNumber>>
    fun observeTimestamps(sinceMillis: Long): Flow<List<Long>>
}
