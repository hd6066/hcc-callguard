package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import `in`.hariom.callguard.database.entity.TemporaryExceptionEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface TemporaryExceptionDao {
    @Insert
    suspend fun insert(entity: TemporaryExceptionEntity): Long

    @Query("DELETE FROM temporary_exceptions WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("DELETE FROM temporary_exceptions WHERE expires_at <= :nowMillis")
    suspend fun deleteExpired(nowMillis: Long)

    @Query("SELECT * FROM temporary_exceptions WHERE match_key = :matchKey AND expires_at > :nowMillis")
    suspend fun findActiveByMatchKey(matchKey: String, nowMillis: Long): List<TemporaryExceptionEntity>

    @Query("SELECT * FROM temporary_exceptions WHERE expires_at > :nowMillis ORDER BY expires_at ASC")
    fun observeActive(nowMillis: Long): Flow<List<TemporaryExceptionEntity>>
}
