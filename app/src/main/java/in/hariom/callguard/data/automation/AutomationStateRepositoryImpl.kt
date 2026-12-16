package `in`.hariom.callguard.data.automation

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import `in`.hariom.callguard.domain.automation.AutomationState
import `in`.hariom.callguard.domain.automation.ProtectionSnapshot
import `in`.hariom.callguard.domain.automation.TemporaryProtection
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

@Singleton
class AutomationStateRepositoryImpl @Inject constructor(
    private val dataStore: DataStore<Preferences>
) : AutomationStateRepository {

    override val state: Flow<AutomationState> = dataStore.data
        .catch { error -> if (error is IOException) emit(emptyPreferences()) else throw error }
        .map { prefs -> prefs.toState() }

    override suspend fun get(): AutomationState = state.first()

    override suspend fun set(state: AutomationState) {
        dataStore.edit { prefs ->
            writeOrRemove(prefs, KEY_ACTIVE_KEY, state.activeKey)
            prefs[KEY_ACTIVE_NAME] = state.activeName
            prefs[KEY_ACTIVE_UNTIL] = state.activeUntilMillis
            prefs[KEY_ACTIVE_MODE] = state.activeMode.name
            prefs[KEY_APPLIED_ENABLED] = state.appliedEnabled
            prefs[KEY_APPLIED_MODE] = state.appliedMode.name
            prefs[KEY_APPLIED_RULES] = state.appliedRules
            prefs[KEY_OVERRIDE] = state.manualOverride

            val previous = state.previous
            if (previous == null) {
                prefs[KEY_HAS_PREVIOUS] = false
            } else {
                prefs[KEY_HAS_PREVIOUS] = true
                prefs[KEY_PREV_ENABLED] = previous.enabled
                prefs[KEY_PREV_MODE] = previous.mode.name
                prefs[KEY_PREV_BLACKLIST] = previous.rules.blacklistEnabled
                prefs[KEY_PREV_WHITELIST] = previous.rules.whitelistEnabled
                prefs[KEY_PREV_UNKNOWN] = previous.rules.blockUnknownCallers
                prefs[KEY_PREV_PRIORITY] = previous.rules.listPriority.name
            }

            val temporary = state.temporary
            if (temporary == null) {
                prefs.remove(KEY_TEMP_UNTIL)
            } else {
                prefs[KEY_TEMP_UNTIL] = temporary.untilMillis
                prefs[KEY_TEMP_MODE] = temporary.mode.name
            }
        }
    }

    private fun writeOrRemove(prefs: androidx.datastore.preferences.core.MutablePreferences, key: Preferences.Key<String>, value: String?) {
        if (value == null) prefs.remove(key) else prefs[key] = value
    }

    private fun Preferences.toState(): AutomationState {
        val defaults = SmartRules()
        val previous = if (this[KEY_HAS_PREVIOUS] == true) {
            ProtectionSnapshot(
                enabled = this[KEY_PREV_ENABLED] ?: false,
                mode = ProtectionMode.fromName(this[KEY_PREV_MODE]),
                rules = SmartRules(
                    blacklistEnabled = this[KEY_PREV_BLACKLIST] ?: defaults.blacklistEnabled,
                    whitelistEnabled = this[KEY_PREV_WHITELIST] ?: defaults.whitelistEnabled,
                    blockUnknownCallers = this[KEY_PREV_UNKNOWN] ?: defaults.blockUnknownCallers,
                    listPriority = ListPriority.fromName(this[KEY_PREV_PRIORITY])
                )
            )
        } else {
            null
        }
        val tempUntil = this[KEY_TEMP_UNTIL]
        return AutomationState(
            activeKey = this[KEY_ACTIVE_KEY],
            activeName = this[KEY_ACTIVE_NAME].orEmpty(),
            activeUntilMillis = this[KEY_ACTIVE_UNTIL] ?: 0L,
            activeMode = ProtectionMode.fromName(this[KEY_ACTIVE_MODE]),
            previous = previous,
            appliedEnabled = this[KEY_APPLIED_ENABLED] ?: false,
            appliedMode = ProtectionMode.fromName(this[KEY_APPLIED_MODE]),
            appliedRules = this[KEY_APPLIED_RULES] ?: false,
            manualOverride = this[KEY_OVERRIDE] ?: false,
            temporary = tempUntil?.let { TemporaryProtection(it, ProtectionMode.fromName(this[KEY_TEMP_MODE])) }
        )
    }

    private companion object {
        val KEY_ACTIVE_KEY = stringPreferencesKey("auto_active_key")
        val KEY_ACTIVE_NAME = stringPreferencesKey("auto_active_name")
        val KEY_ACTIVE_UNTIL = longPreferencesKey("auto_active_until")
        val KEY_ACTIVE_MODE = stringPreferencesKey("auto_active_mode")
        val KEY_APPLIED_ENABLED = booleanPreferencesKey("auto_applied_enabled")
        val KEY_APPLIED_MODE = stringPreferencesKey("auto_applied_mode")
        val KEY_APPLIED_RULES = booleanPreferencesKey("auto_applied_rules")
        val KEY_OVERRIDE = booleanPreferencesKey("auto_manual_override")
        val KEY_HAS_PREVIOUS = booleanPreferencesKey("auto_has_previous")
        val KEY_PREV_ENABLED = booleanPreferencesKey("auto_prev_enabled")
        val KEY_PREV_MODE = stringPreferencesKey("auto_prev_mode")
        val KEY_PREV_BLACKLIST = booleanPreferencesKey("auto_prev_blacklist")
        val KEY_PREV_WHITELIST = booleanPreferencesKey("auto_prev_whitelist")
        val KEY_PREV_UNKNOWN = booleanPreferencesKey("auto_prev_unknown")
        val KEY_PREV_PRIORITY = stringPreferencesKey("auto_prev_priority")
        val KEY_TEMP_UNTIL = longPreferencesKey("auto_temp_until")
        val KEY_TEMP_MODE = stringPreferencesKey("auto_temp_mode")
    }
}
