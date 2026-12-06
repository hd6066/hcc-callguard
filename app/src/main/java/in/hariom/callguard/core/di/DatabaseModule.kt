package `in`.hariom.callguard.core.di

import android.content.Context
import androidx.room.Room
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import `in`.hariom.callguard.database.CallGuardDatabase
import `in`.hariom.callguard.database.dao.AppMetaDao
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object DatabaseModule {

    // No destructive fallback: schema changes must ship real migrations.
    @Provides
    @Singleton
    fun provideDatabase(@ApplicationContext context: Context): CallGuardDatabase =
        Room.databaseBuilder(context, CallGuardDatabase::class.java, CallGuardDatabase.NAME)
            .build()

    @Provides
    fun provideAppMetaDao(database: CallGuardDatabase): AppMetaDao = database.appMetaDao()
}
