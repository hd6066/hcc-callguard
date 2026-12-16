package `in`.hariom.callguard.database

import androidx.room.Database
import androidx.room.RoomDatabase
import `in`.hariom.callguard.database.dao.AppMetaDao
import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.database.entity.AppMetaEntity
import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.dao.ProfileDao
import `in`.hariom.callguard.database.dao.ScheduleDao
import `in`.hariom.callguard.database.dao.TemporaryExceptionDao
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
import `in`.hariom.callguard.database.entity.ScheduleEntity
import `in`.hariom.callguard.database.entity.TemporaryExceptionEntity
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import `in`.hariom.callguard.database.entity.ProtectionProfileEntity
import `in`.hariom.callguard.database.entity.BlockedNumberEntity
import `in`.hariom.callguard.database.entity.TrustedNumberEntity

@Database(
    entities = [
        AppMetaEntity::class,
        TrustedNumberEntity::class,
        BlockedNumberEntity::class,
        BlockedCallEntity::class,
        ProtectionProfileEntity::class,
        FirewallRuleEntity::class,
        ScheduleEntity::class,
        TemporaryExceptionEntity::class
    ],
    version = 6,
    exportSchema = true
)
abstract class CallGuardDatabase : RoomDatabase() {
    abstract fun appMetaDao(): AppMetaDao
    abstract fun trustedNumberDao(): TrustedNumberDao
    abstract fun blockedNumberDao(): BlockedNumberDao
    abstract fun blockedCallDao(): BlockedCallDao
    abstract fun profileDao(): ProfileDao
    abstract fun firewallRuleDao(): FirewallRuleDao
    abstract fun scheduleDao(): ScheduleDao
    abstract fun temporaryExceptionDao(): TemporaryExceptionDao

    companion object {
        const val NAME = "hcc_callguard.db"
    }
}
