package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import kotlinx.coroutines.flow.Flow

interface BlockedCallRepository {
    suspend fun record(
        number: NormalizedNumber.Valid?,
        reason: DecisionReason,
        mode: ProtectionMode,
        ruleLabel: String? = null
    )

    fun observeTotalCount(): Flow<Int>
    fun observeCountSince(sinceMillis: Long): Flow<Int>
    fun observeRecent(limit: Int): Flow<List<BlockedCall>>
}
