package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Update
import `in`.hariom.callguard.database.entity.BlockedNumberEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface BlockedNumberDao {
    @Insert
    suspend fun insert(entity: BlockedNumberEntity): Long

    @Update
    suspend fun update(entity: BlockedNumberEntity)

    @Query("DELETE FROM blocked_numbers")
    suspend fun deleteAll()

    @Query("DELETE FROM blocked_numbers WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT * FROM blocked_numbers WHERE id = :id")
    suspend fun findById(id: Long): BlockedNumberEntity?

    @Query("SELECT * FROM blocked_numbers WHERE match_key = :matchKey")
    suspend fun findByMatchKey(matchKey: String): List<BlockedNumberEntity>

    @Query("SELECT * FROM blocked_numbers")
    fun observeAll(): Flow<List<BlockedNumberEntity>>
}
