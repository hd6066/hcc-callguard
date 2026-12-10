package `in`.hariom.callguard.data.whatsapp

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import `in`.hariom.callguard.domain.model.WhatsAppSettings
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

@Singleton
class WhatsAppSettingsRepositoryImpl @Inject constructor(
    private val dataStore: DataStore<Preferences>
) : WhatsAppSettingsRepository {

    override val settings: Flow<WhatsAppSettings> = dataStore.data
        .catch { error -> if (error is IOException) emit(emptyPreferences()) else throw error }
        .map { prefs ->
            val defaults = WhatsAppSettings()
            WhatsAppSettings(
                enabled = prefs[KEY_ENABLED] ?: defaults.enabled,
                hideMessages = prefs[KEY_HIDE_MESSAGES] ?: defaults.hideMessages,
                declineCalls = prefs[KEY_DECLINE_CALLS] ?: defaults.declineCalls,
                declineKeywords = prefs[KEY_KEYWORDS] ?: defaults.declineKeywords,
                hiddenCount = prefs[KEY_HIDDEN] ?: 0,
                declinedCount = prefs[KEY_DECLINED] ?: 0,
                declineMissingCount = prefs[KEY_MISSING] ?: 0,
                lastEvent = prefs[KEY_LAST_EVENT].orEmpty(),
                lastEventMillis = prefs[KEY_LAST_EVENT_TIME] ?: 0L
            )
        }

    override suspend fun get(): WhatsAppSettings = settings.first()

    override suspend fun setEnabled(enabled: Boolean) {
        dataStore.edit { it[KEY_ENABLED] = enabled }
    }

    override suspend fun setHideMessages(enabled: Boolean) {
        dataStore.edit { it[KEY_HIDE_MESSAGES] = enabled }
    }

    override suspend fun setDeclineCalls(enabled: Boolean) {
        dataStore.edit { it[KEY_DECLINE_CALLS] = enabled }
    }

    override suspend fun setDeclineKeywords(keywords: String) {
        dataStore.edit { it[KEY_KEYWORDS] = keywords.trim() }
    }

    override suspend fun recordEvent(text: String, nowMillis: Long) {
        dataStore.edit {
            it[KEY_LAST_EVENT] = text
            it[KEY_LAST_EVENT_TIME] = nowMillis
        }
    }

    override suspend fun countHidden() = increment(KEY_HIDDEN)

    override suspend fun countDeclined() = increment(KEY_DECLINED)

    override suspend fun countDeclineMissing() = increment(KEY_MISSING)

    private suspend fun increment(key: Preferences.Key<Int>) {
        dataStore.edit { it[key] = (it[key] ?: 0) + 1 }
    }

    private companion object {
        val KEY_ENABLED = booleanPreferencesKey("whatsapp_enabled")
        val KEY_HIDE_MESSAGES = booleanPreferencesKey("whatsapp_hide_messages")
        val KEY_DECLINE_CALLS = booleanPreferencesKey("whatsapp_decline_calls")
        val KEY_KEYWORDS = stringPreferencesKey("whatsapp_decline_keywords")
        val KEY_HIDDEN = intPreferencesKey("whatsapp_hidden_count")
        val KEY_DECLINED = intPreferencesKey("whatsapp_declined_count")
        val KEY_MISSING = intPreferencesKey("whatsapp_decline_missing_count")
        val KEY_LAST_EVENT = stringPreferencesKey("whatsapp_last_event")
        val KEY_LAST_EVENT_TIME = longPreferencesKey("whatsapp_last_event_time")
    }
}
