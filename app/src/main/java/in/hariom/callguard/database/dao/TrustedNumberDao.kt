package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Query
import `in`.hariom.callguard.database.entity.TrustedNumberEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface TrustedNumberDao {
    @Query("SELECT * FROM trusted_numbers WHERE match_key = :matchKey")
    suspend fun findByMatchKey(matchKey: String): List<TrustedNumberEntity>

    @Query("SELECT COUNT(*) FROM trusted_numbers")
    fun observeCount(): Flow<Int>
}
