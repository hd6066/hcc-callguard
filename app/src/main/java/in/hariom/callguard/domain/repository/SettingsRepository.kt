package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.AccentColor
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ThemeMode
import kotlinx.coroutines.flow.Flow

interface SettingsRepository {
    val themeMode: Flow<ThemeMode>
    val accentColor: Flow<AccentColor>
    val protectionMode: Flow<ProtectionMode>
    val protectionEnabled: Flow<Boolean>
    val onboardingCompleted: Flow<Boolean>
    val contactsPermissionRequested: Flow<Boolean>

    suspend fun setThemeMode(mode: ThemeMode)
    suspend fun setAccentColor(accent: AccentColor)
    suspend fun setProtectionMode(mode: ProtectionMode)
    suspend fun setProtectionEnabled(enabled: Boolean)
    suspend fun setOnboardingCompleted(completed: Boolean)
    suspend fun setContactsPermissionRequested(requested: Boolean)
}
