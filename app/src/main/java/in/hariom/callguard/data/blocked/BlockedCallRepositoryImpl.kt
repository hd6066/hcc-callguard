package `in`.hariom.callguard.data.blocked

import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import java.time.ZoneId
import java.util.Locale
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

@Singleton
class BlockedCallRepositoryImpl @Inject constructor(
    private val dao: BlockedCallDao
) : BlockedCallRepository {

    /** Only calls that HCC CALLGUARD itself blocked are stored. Allowed calls are never recorded. */
    override suspend fun record(
        number: NormalizedNumber.Valid?,
        reason: DecisionReason,
        mode: ProtectionMode,
        ruleLabel: String?,
        ruleId: String?,
        contactName: String?
    ) {
        dao.insert(
            BlockedCallEntity(
                timestampMillis = System.currentTimeMillis(),
                number = number?.canonical,
                reason = reason.name,
                mode = mode.name,
                ruleLabel = ruleLabel,
                ruleId = ruleId,
                contactName = contactName
            )
        )
    }

    override fun observeTotalCount(): Flow<Int> = dao.observeTotal()

    override fun observeCountSince(sinceMillis: Long): Flow<Int> = dao.observeSince(sinceMillis)

    override fun observeRecent(limit: Int): Flow<List<BlockedCall>> =
        dao.observeRecent(limit).map { rows -> rows.map { it.toModel() } }

    override fun observeFiltered(filter: BlockedCallFilter, limit: Int): Flow<List<BlockedCall>> {
        val args = FilterArgs.from(filter)
        val rows = if (filter.newestFirst) {
            dao.observeFilteredNewest(args.from, args.noReasons, args.reasons, args.number, args.query, limit)
        } else {
            dao.observeFilteredOldest(args.from, args.noReasons, args.reasons, args.number, args.query, limit)
        }
        return rows.map { list -> list.map { it.toModel() } }
    }

    override fun observeFilteredCount(filter: BlockedCallFilter): Flow<Int> {
        val args = FilterArgs.from(filter)
        return dao.observeFilteredCount(args.from, args.noReasons, args.reasons, args.number, args.query)
    }

    // SQLite treats a negative LIMIT as "no limit".
    override suspend fun getFiltered(filter: BlockedCallFilter): List<BlockedCall> =
        observeFiltered(filter, limit = -1).first()

    override suspend fun delete(id: Long) = dao.deleteById(id)

    override suspend fun clearAll() = dao.clearAll()

    private class FilterArgs(
        val from: Long,
        val noReasons: Int,
        val reasons: List<String>,
        val number: String?,
        val query: String
    ) {
        companion object {
            fun from(filter: BlockedCallFilter): FilterArgs {
                val reasons = filter.reasons.map { it.name }
                return FilterArgs(
                    from = filter.dateRange.sinceMillis(System.currentTimeMillis(), ZoneId.systemDefault()),
                    noReasons = if (reasons.isEmpty()) 1 else 0,
                    reasons = reasons,
                    number = filter.number,
                    query = filter.query.trim().lowercase(Locale.ROOT)
                )
            }
        }
    }

    private fun BlockedCallEntity.toModel() = BlockedCall(
        id = id,
        timestampMillis = timestampMillis,
        number = number,
        reason = DecisionReason.fromName(reason),
        mode = ProtectionMode.fromName(mode),
        ruleLabel = ruleLabel,
        ruleId = ruleId,
        contactName = contactName
    )
}
