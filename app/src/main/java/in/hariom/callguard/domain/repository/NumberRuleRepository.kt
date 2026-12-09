package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
import kotlinx.coroutines.flow.Flow

interface NumberRuleRepository {
    suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch?

    /** When a number is listed more than once, an emergency entry is preferred. */
    suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch?

    fun observeTrustedCount(): Flow<Int>
}
