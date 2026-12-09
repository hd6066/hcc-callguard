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
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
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
        FirewallRuleEntity::class
    ],
    version = 5,
    exportSchema = true
)
abstract class CallGuardDatabase : RoomDatabase() {
    abstract fun appMetaDao(): AppMetaDao
    abstract fun trustedNumberDao(): TrustedNumberDao
    abstract fun blockedNumberDao(): BlockedNumberDao
    abstract fun blockedCallDao(): BlockedCallDao
    abstract fun profileDao(): ProfileDao
    abstract fun firewallRuleDao(): FirewallRuleDao

    companion object {
        const val NAME = "hcc_callguard.db"
    }
}
