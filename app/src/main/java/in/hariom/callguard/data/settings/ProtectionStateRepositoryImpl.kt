package `in`.hariom.callguard.data.settings

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import `in`.hariom.callguard.domain.model.ProtectionState
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import `in`.hariom.callguard.domain.repository.SettingsRepository
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

@Singleton
class ProtectionStateRepositoryImpl @Inject constructor(
    private val settings: SettingsRepository,
    private val smartRules: SmartRulesRepository,
    private val dataStore: DataStore<Preferences>
) : ProtectionStateRepository {

    override suspend fun get(): ProtectionState = ProtectionState(
        enabled = settings.protectionEnabled.first(),
        mode = settings.protectionMode.first(),
        rules = smartRules.get(),
        pauseNotified = dataStore.data
            .catch { error -> if (error is IOException) emit(emptyPreferences()) else throw error }
            .map { it[KEY_PAUSE_NOTIFIED] ?: false }
            .first()
    )

    override suspend fun setPauseNotified(notified: Boolean) {
        dataStore.edit { it[KEY_PAUSE_NOTIFIED] = notified }
    }

    private companion object {
        val KEY_PAUSE_NOTIFIED = booleanPreferencesKey("pause_notified")
    }
}
