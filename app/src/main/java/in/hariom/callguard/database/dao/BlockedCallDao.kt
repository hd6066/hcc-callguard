package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import kotlinx.coroutines.flow.Flow

/**
 * Shared filter. [query] must already be lower case. Text is matched with instr() rather than
 * LIKE, so a typed % or _ is just a character. An empty reason list means "all reasons".
 */
internal const val BLOCKED_CALL_FILTER =
    "timestamp >= :fromMillis " +
        "AND (:noReasons = 1 OR reason IN (:reasons)) " +
        "AND (:number IS NULL OR number = :number) " +
        "AND (:query = '' " +
        "OR instr(lower(COALESCE(number, '')), :query) > 0 " +
        "OR instr(lower(COALESCE(contact_name, '')), :query) > 0 " +
        "OR instr(lower(COALESCE(rule_label, '')), :query) > 0)"

@Dao
interface BlockedCallDao {
    @Insert
    suspend fun insert(entity: BlockedCallEntity)

    @Query("SELECT COUNT(*) FROM blocked_calls")
    fun observeTotal(): Flow<Int>

    @Query("SELECT COUNT(*) FROM blocked_calls WHERE timestamp >= :sinceMillis")
    fun observeSince(sinceMillis: Long): Flow<Int>

    @Query("SELECT * FROM blocked_calls ORDER BY timestamp DESC LIMIT :limit")
    fun observeRecent(limit: Int): Flow<List<BlockedCallEntity>>

    @Query("SELECT * FROM blocked_calls WHERE $BLOCKED_CALL_FILTER ORDER BY timestamp DESC LIMIT :limit")
    fun observeFilteredNewest(
        fromMillis: Long,
        noReasons: Int,
        reasons: List<String>,
        number: String?,
        query: String,
        limit: Int
    ): Flow<List<BlockedCallEntity>>

    @Query("SELECT * FROM blocked_calls WHERE $BLOCKED_CALL_FILTER ORDER BY timestamp ASC LIMIT :limit")
    fun observeFilteredOldest(
        fromMillis: Long,
        noReasons: Int,
        reasons: List<String>,
        number: String?,
        query: String,
        limit: Int
    ): Flow<List<BlockedCallEntity>>

    @Query("SELECT COUNT(*) FROM blocked_calls WHERE $BLOCKED_CALL_FILTER")
    fun observeFilteredCount(
        fromMillis: Long,
        noReasons: Int,
        reasons: List<String>,
        number: String?,
        query: String
    ): Flow<Int>

    @Query("DELETE FROM blocked_calls WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("DELETE FROM blocked_calls")
    suspend fun clearAll()
}
