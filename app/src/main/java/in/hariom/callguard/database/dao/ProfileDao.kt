package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import `in`.hariom.callguard.database.entity.ProtectionProfileEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface ProfileDao {
    @Insert
    suspend fun insert(entity: ProtectionProfileEntity): Long

    @Query("DELETE FROM protection_profiles")
    suspend fun deleteAll()

    @Query("DELETE FROM protection_profiles WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT COUNT(*) FROM protection_profiles WHERE LOWER(name) = LOWER(:name)")
    suspend fun countByName(name: String): Int

    @Query("SELECT * FROM protection_profiles ORDER BY created_at DESC")
    fun observeAll(): Flow<List<ProtectionProfileEntity>>
}
