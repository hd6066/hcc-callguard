package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import `in`.hariom.callguard.database.entity.AppMetaEntity

@Dao
interface AppMetaDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(entity: AppMetaEntity)

    @Query("SELECT meta_value FROM app_meta WHERE meta_key = :key LIMIT 1")
    suspend fun get(key: String): String?
}
