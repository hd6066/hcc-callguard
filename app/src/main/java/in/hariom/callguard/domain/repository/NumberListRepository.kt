package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import kotlinx.coroutines.flow.Flow

interface NumberListRepository {
    fun observeAll(): Flow<List<NumberEntry>>
    suspend fun add(rawNumber: String, label: String, isEmergency: Boolean): SaveResult
    suspend fun update(id: Long, rawNumber: String, label: String, isEmergency: Boolean): SaveResult
    suspend fun delete(id: Long)
}

/** The whitelist. */
interface TrustedNumbersRepository : NumberListRepository

/** The blacklist. The emergency flag is ignored here. */
interface BlockedNumbersRepository : NumberListRepository {
    /** Removes the number from the blacklist. Returns true if it was there. */
    suspend fun removeNumber(rawNumber: String): Boolean
}
