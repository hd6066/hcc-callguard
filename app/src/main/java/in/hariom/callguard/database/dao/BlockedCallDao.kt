package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import kotlinx.coroutines.flow.Flow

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
}
