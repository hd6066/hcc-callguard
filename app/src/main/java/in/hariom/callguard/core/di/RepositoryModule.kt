package `in`.hariom.callguard.core.di

import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import `in`.hariom.callguard.data.settings.SettingsRepositoryImpl
import `in`.hariom.callguard.data.blocked.BlockedCallRepositoryImpl
import `in`.hariom.callguard.data.contacts.ContactLookupRepositoryImpl
import `in`.hariom.callguard.data.rules.NumberRuleRepositoryImpl
import `in`.hariom.callguard.data.settings.ProtectionStateRepositoryImpl
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
import `in`.hariom.callguard.data.update.UpdateRepositoryImpl
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.UpdateRepository
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
abstract class RepositoryModule {

    @Binds
    @Singleton
    abstract fun bindSettingsRepository(impl: SettingsRepositoryImpl): SettingsRepository

    @Binds
    @Singleton
    abstract fun bindProtectionStateRepository(
        impl: ProtectionStateRepositoryImpl
    ): ProtectionStateRepository

    @Binds
    @Singleton
    abstract fun bindContactLookupRepository(
        impl: ContactLookupRepositoryImpl
    ): ContactLookupRepository

    @Binds
    @Singleton
    abstract fun bindNumberRuleRepository(impl: NumberRuleRepositoryImpl): NumberRuleRepository

    @Binds
    @Singleton
    abstract fun bindBlockedCallRepository(impl: BlockedCallRepositoryImpl): BlockedCallRepository

    @Binds
    @Singleton
    abstract fun bindUpdateRepository(impl: UpdateRepositoryImpl): UpdateRepository
}
