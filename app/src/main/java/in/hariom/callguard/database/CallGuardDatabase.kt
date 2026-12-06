package `in`.hariom.callguard.database

import androidx.room.Database
import androidx.room.RoomDatabase
import `in`.hariom.callguard.database.dao.AppMetaDao
import `in`.hariom.callguard.database.entity.AppMetaEntity

@Database(
    entities = [AppMetaEntity::class],
    version = 1,
    exportSchema = true
)
abstract class CallGuardDatabase : RoomDatabase() {
    abstract fun appMetaDao(): AppMetaDao

    companion object {
        const val NAME = "hcc_callguard.db"
    }
}
