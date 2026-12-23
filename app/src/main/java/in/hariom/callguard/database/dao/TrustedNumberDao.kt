package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Update
import `in`.hariom.callguard.database.entity.TrustedNumberEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface TrustedNumberDao {
    @Insert
    suspend fun insert(entity: TrustedNumberEntity): Long

    @Update
    suspend fun update(entity: TrustedNumberEntity)

    @Query("DELETE FROM trusted_numbers")
    suspend fun deleteAll()

    @Query("DELETE FROM trusted_numbers WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT * FROM trusted_numbers WHERE id = :id")
    suspend fun findById(id: Long): TrustedNumberEntity?

    @Query("SELECT * FROM trusted_numbers WHERE match_key = :matchKey")
    suspend fun findByMatchKey(matchKey: String): List<TrustedNumberEntity>

    @Query("SELECT * FROM trusted_numbers")
    fun observeAll(): Flow<List<TrustedNumberEntity>>

    @Query("SELECT COUNT(*) FROM trusted_numbers")
    fun observeCount(): Flow<Int>
}
