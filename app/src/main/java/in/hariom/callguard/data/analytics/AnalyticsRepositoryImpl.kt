package `in`.hariom.callguard.data.analytics

import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.domain.analytics.ModeCount
import `in`.hariom.callguard.domain.analytics.ReasonCount
import `in`.hariom.callguard.domain.analytics.TopNumber
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.AnalyticsRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class AnalyticsRepositoryImpl @Inject constructor(
    private val dao: BlockedCallDao
) : AnalyticsRepository {

    override fun observeTotal(): Flow<Int> = dao.observeTotal()

    override fun observeSince(sinceMillis: Long): Flow<Int> = dao.observeSince(sinceMillis)

    override fun observeReasonCounts(sinceMillis: Long): Flow<List<ReasonCount>> =
        dao.observeReasonCounts(sinceMillis).map { rows ->
            rows.map { ReasonCount(DecisionReason.fromName(it.reason), it.total) }
        }

    override fun observeModeCounts(sinceMillis: Long): Flow<List<ModeCount>> =
        dao.observeModeCounts(sinceMillis).map { rows ->
            rows.map { ModeCount(ProtectionMode.fromName(it.mode), it.total) }
        }

    override fun observeHiddenCount(sinceMillis: Long): Flow<Int> = dao.observeHiddenCount(sinceMillis)

    override fun observeTopNumbers(sinceMillis: Long, limit: Int): Flow<List<TopNumber>> =
        dao.observeTopNumbers(sinceMillis, limit).map { rows ->
            rows.map { TopNumber(it.number, it.contactName, it.total, it.lastTimestamp) }
        }

    override fun observeTimestamps(sinceMillis: Long): Flow<List<Long>> =
        dao.observeTimestamps(sinceMillis)
}
