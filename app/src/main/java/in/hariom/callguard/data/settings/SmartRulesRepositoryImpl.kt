package `in`.hariom.callguard.data.settings

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

@Singleton
class SmartRulesRepositoryImpl @Inject constructor(
    private val dataStore: DataStore<Preferences>
) : SmartRulesRepository {

    override val rules: Flow<SmartRules> = dataStore.data
        .catch { error -> if (error is IOException) emit(emptyPreferences()) else throw error }
        .map { prefs ->
            val defaults = SmartRules()
            SmartRules(
                blacklistEnabled = prefs[KEY_BLACKLIST] ?: defaults.blacklistEnabled,
                whitelistEnabled = prefs[KEY_WHITELIST] ?: defaults.whitelistEnabled,
                blockUnknownCallers = prefs[KEY_BLOCK_UNKNOWN] ?: defaults.blockUnknownCallers,
                listPriority = ListPriority.fromName(prefs[KEY_PRIORITY])
            )
        }

    override suspend fun get(): SmartRules = rules.first()

    override suspend fun set(rules: SmartRules) {
        dataStore.edit { prefs ->
            prefs[KEY_BLACKLIST] = rules.blacklistEnabled
            prefs[KEY_WHITELIST] = rules.whitelistEnabled
            prefs[KEY_BLOCK_UNKNOWN] = rules.blockUnknownCallers
            prefs[KEY_PRIORITY] = rules.listPriority.name
        }
    }

    private companion object {
        val KEY_BLACKLIST = booleanPreferencesKey("smart_blacklist_enabled")
        val KEY_WHITELIST = booleanPreferencesKey("smart_whitelist_enabled")
        val KEY_BLOCK_UNKNOWN = booleanPreferencesKey("smart_block_unknown")
        val KEY_PRIORITY = stringPreferencesKey("smart_list_priority")
    }
}
