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
import `in`.hariom.callguard.data.profiles.ProfileRepositoryImpl
import `in`.hariom.callguard.data.rules.BlockedNumbersRepositoryImpl
import `in`.hariom.callguard.data.rules.TrustedNumbersRepositoryImpl
import `in`.hariom.callguard.data.settings.SmartRulesRepositoryImpl
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import `in`.hariom.callguard.data.firewall.FirewallRuleRepositoryImpl
import `in`.hariom.callguard.data.whatsapp.WhatsAppSettingsRepositoryImpl
import `in`.hariom.callguard.data.automation.AutomationStateRepositoryImpl
import `in`.hariom.callguard.data.automation.ProtectionControllerImpl
import `in`.hariom.callguard.data.automation.ScheduleRepositoryImpl
import `in`.hariom.callguard.data.automation.TemporaryExceptionRepositoryImpl
import `in`.hariom.callguard.domain.automation.ProtectionController
import `in`.hariom.callguard.data.analytics.AnalyticsRepositoryImpl
import `in`.hariom.callguard.data.backup.BackupRepositoryImpl
import `in`.hariom.callguard.domain.repository.AnalyticsRepository
import `in`.hariom.callguard.data.privacy.DataManagementRepositoryImpl
import `in`.hariom.callguard.data.security.SecurityRepositoryImpl
import `in`.hariom.callguard.domain.repository.BackupRepository
import `in`.hariom.callguard.domain.repository.DataManagementRepository
import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.security.Pepper
import `in`.hariom.callguard.domain.security.PinStore
import `in`.hariom.callguard.security.AndroidKeystorePepper
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import `in`.hariom.callguard.domain.repository.ScheduleRepository
import `in`.hariom.callguard.domain.repository.TemporaryExceptionRepository
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
import `in`.hariom.callguard.domain.repository.ProfileRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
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

    @Binds
    @Singleton
    abstract fun bindSmartRulesRepository(impl: SmartRulesRepositoryImpl): SmartRulesRepository

    @Binds
    @Singleton
    abstract fun bindTrustedNumbersRepository(
        impl: TrustedNumbersRepositoryImpl
    ): TrustedNumbersRepository

    @Binds
    @Singleton
    abstract fun bindBlockedNumbersRepository(
        impl: BlockedNumbersRepositoryImpl
    ): BlockedNumbersRepository

    @Binds
    @Singleton
    abstract fun bindProfileRepository(impl: ProfileRepositoryImpl): ProfileRepository

    @Binds
    @Singleton
    abstract fun bindFirewallRuleRepository(
        impl: FirewallRuleRepositoryImpl
    ): FirewallRuleRepository

    @Binds
    @Singleton
    abstract fun bindWhatsAppSettingsRepository(
        impl: WhatsAppSettingsRepositoryImpl
    ): WhatsAppSettingsRepository

    @Binds
    @Singleton
    abstract fun bindScheduleRepository(impl: ScheduleRepositoryImpl): ScheduleRepository

    @Binds
    @Singleton
    abstract fun bindTemporaryExceptionRepository(
        impl: TemporaryExceptionRepositoryImpl
    ): TemporaryExceptionRepository

    @Binds
    @Singleton
    abstract fun bindAutomationStateRepository(
        impl: AutomationStateRepositoryImpl
    ): AutomationStateRepository

    @Binds
    @Singleton
    abstract fun bindProtectionController(impl: ProtectionControllerImpl): ProtectionController

    @Binds
    @Singleton
    abstract fun bindAnalyticsRepository(impl: AnalyticsRepositoryImpl): AnalyticsRepository

    @Binds
    @Singleton
    abstract fun bindBackupRepository(impl: BackupRepositoryImpl): BackupRepository

    @Binds
    @Singleton
    abstract fun bindSecurityRepository(impl: SecurityRepositoryImpl): SecurityRepository

    @Binds
    @Singleton
    abstract fun bindPinStore(impl: SecurityRepositoryImpl): PinStore

    @Binds
    @Singleton
    abstract fun bindPepper(impl: AndroidKeystorePepper): Pepper

    @Binds
    @Singleton
    abstract fun bindDataManagementRepository(
        impl: DataManagementRepositoryImpl
    ): DataManagementRepository
}
