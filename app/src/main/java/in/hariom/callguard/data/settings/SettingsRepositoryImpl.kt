package `in`.hariom.callguard.data.settings

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.domain.repository.SettingsRepository
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.map

@Singleton
class SettingsRepositoryImpl @Inject constructor(
    private val dataStore: DataStore<Preferences>
) : SettingsRepository {

    private val preferences: Flow<Preferences> = dataStore.data.catch { error ->
        if (error is IOException) emit(emptyPreferences()) else throw error
    }

    override val themeMode: Flow<ThemeMode> =
        preferences.map { ThemeMode.fromName(it[KEY_THEME_MODE]) }

    override val accentColor: Flow<AccentColor> =
        preferences.map { AccentColor.fromName(it[KEY_ACCENT_COLOR]) }

    override val protectionMode: Flow<ProtectionMode> =
        preferences.map { ProtectionMode.fromName(it[KEY_PROTECTION_MODE]) }

    override val protectionEnabled: Flow<Boolean> =
        preferences.map { it[KEY_PROTECTION_ENABLED] ?: false }

    override val onboardingCompleted: Flow<Boolean> =
        preferences.map { it[KEY_ONBOARDING_COMPLETED] ?: false }

    override suspend fun setThemeMode(mode: ThemeMode) {
        dataStore.edit { it[KEY_THEME_MODE] = mode.name }
    }

    override suspend fun setAccentColor(accent: AccentColor) {
        dataStore.edit { it[KEY_ACCENT_COLOR] = accent.name }
    }

    override suspend fun setProtectionMode(mode: ProtectionMode) {
        dataStore.edit { it[KEY_PROTECTION_MODE] = mode.name }
    }

    override suspend fun setProtectionEnabled(enabled: Boolean) {
        dataStore.edit { it[KEY_PROTECTION_ENABLED] = enabled }
    }

    override suspend fun setOnboardingCompleted(completed: Boolean) {
        dataStore.edit { it[KEY_ONBOARDING_COMPLETED] = completed }
    }

    override val contactsPermissionRequested: Flow<Boolean> =
        preferences.map { it[KEY_CONTACTS_REQUESTED] ?: false }

    override suspend fun setContactsPermissionRequested(requested: Boolean) {
        dataStore.edit { it[KEY_CONTACTS_REQUESTED] = requested }
    }

    private companion object {
        val KEY_THEME_MODE = stringPreferencesKey("theme_mode")
        val KEY_ACCENT_COLOR = stringPreferencesKey("accent_color")
        val KEY_PROTECTION_MODE = stringPreferencesKey("protection_mode")
        val KEY_PROTECTION_ENABLED = booleanPreferencesKey("protection_enabled")
        val KEY_ONBOARDING_COMPLETED = booleanPreferencesKey("onboarding_completed")
        val KEY_CONTACTS_REQUESTED = booleanPreferencesKey("contacts_permission_requested")
    }
}
