package `in`.hariom.callguard.core.di

import android.content.Context
import androidx.room.Room
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import `in`.hariom.callguard.database.CallGuardDatabase
import `in`.hariom.callguard.database.CallGuardMigrations
import `in`.hariom.callguard.database.dao.AppMetaDao
import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.dao.ScheduleDao
import `in`.hariom.callguard.database.dao.TemporaryExceptionDao
import `in`.hariom.callguard.database.dao.ProfileDao
import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object DatabaseModule {

    // No destructive fallback: schema changes must ship real migrations.
    @Provides
    @Singleton
    fun provideDatabase(@ApplicationContext context: Context): CallGuardDatabase =
        Room.databaseBuilder(context, CallGuardDatabase::class.java, CallGuardDatabase.NAME)
            .addMigrations(
                CallGuardMigrations.MIGRATION_1_2,
                CallGuardMigrations.MIGRATION_2_3,
                CallGuardMigrations.MIGRATION_3_4,
                CallGuardMigrations.MIGRATION_4_5,
                CallGuardMigrations.MIGRATION_5_6
            )
            .build()

    @Provides
    fun provideAppMetaDao(database: CallGuardDatabase): AppMetaDao = database.appMetaDao()

    @Provides
    fun provideTrustedNumberDao(database: CallGuardDatabase): TrustedNumberDao =
        database.trustedNumberDao()

    @Provides
    fun provideBlockedNumberDao(database: CallGuardDatabase): BlockedNumberDao =
        database.blockedNumberDao()

    @Provides
    fun provideBlockedCallDao(database: CallGuardDatabase): BlockedCallDao =
        database.blockedCallDao()

    @Provides
    fun provideProfileDao(database: CallGuardDatabase): ProfileDao = database.profileDao()

    @Provides
    fun provideFirewallRuleDao(database: CallGuardDatabase): FirewallRuleDao =
        database.firewallRuleDao()

    @Provides
    fun provideScheduleDao(database: CallGuardDatabase): ScheduleDao = database.scheduleDao()

    @Provides
    fun provideTemporaryExceptionDao(database: CallGuardDatabase): TemporaryExceptionDao =
        database.temporaryExceptionDao()
}
