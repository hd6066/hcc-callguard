package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.NormalizedNumber
import kotlinx.coroutines.flow.Flow

interface NumberRuleRepository {
    suspend fun isBlacklisted(number: NormalizedNumber.Valid): Boolean
    suspend fun isTrusted(number: NormalizedNumber.Valid): Boolean
    fun observeTrustedCount(): Flow<Int>
}
