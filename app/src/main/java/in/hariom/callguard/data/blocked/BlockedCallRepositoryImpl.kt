package `in`.hariom.callguard.data.blocked

import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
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
        ruleLabel: String?
    ) {
        dao.insert(
            BlockedCallEntity(
                timestampMillis = System.currentTimeMillis(),
                number = number?.canonical,
                reason = reason.name,
                mode = mode.name,
                ruleLabel = ruleLabel
            )
        )
    }

    override fun observeTotalCount(): Flow<Int> = dao.observeTotal()

    override fun observeCountSince(sinceMillis: Long): Flow<Int> = dao.observeSince(sinceMillis)

    override fun observeRecent(limit: Int): Flow<List<BlockedCall>> =
        dao.observeRecent(limit).map { rows ->
            rows.map { row ->
                BlockedCall(
                    id = row.id,
                    timestampMillis = row.timestampMillis,
                    number = row.number,
                    reason = DecisionReason.fromName(row.reason),
                    mode = ProtectionMode.fromName(row.mode),
                    ruleLabel = row.ruleLabel
                )
            }
        }
}
