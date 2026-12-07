package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Query
import `in`.hariom.callguard.database.entity.BlockedNumberEntity

@Dao
interface BlockedNumberDao {
    @Query("SELECT * FROM blocked_numbers WHERE match_key = :matchKey")
    suspend fun findByMatchKey(matchKey: String): List<BlockedNumberEntity>
}
