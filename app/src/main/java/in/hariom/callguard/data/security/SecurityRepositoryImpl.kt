package `in`.hariom.callguard.data.security

import android.util.Base64
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.security.AttemptState
import `in`.hariom.callguard.domain.security.PinStore
import `in`.hariom.callguard.domain.security.SecuritySettings
import `in`.hariom.callguard.domain.security.StoredPin
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

/** Lock settings and the PIN verifier live in the app's private DataStore. */
@Singleton
class SecurityRepositoryImpl @Inject constructor(
    private val dataStore: DataStore<Preferences>
) : SecurityRepository, PinStore {

    private val preferences: Flow<Preferences> = dataStore.data
        .catch { error -> if (error is IOException) emit(emptyPreferences()) else throw error }

    override val settings: Flow<SecuritySettings> = preferences.map { prefs ->
        val defaults = SecuritySettings()
        SecuritySettings(
            lockEnabled = prefs[KEY_LOCK] ?: defaults.lockEnabled,
            biometricEnabled = prefs[KEY_BIOMETRIC] ?: defaults.biometricEnabled,
            autoLockSeconds = prefs[KEY_AUTO_LOCK] ?: defaults.autoLockSeconds,
            hideInRecents = prefs[KEY_HIDE] ?: defaults.hideInRecents
        )
    }

    override suspend fun setLockEnabled(enabled: Boolean) {
        dataStore.edit { it[KEY_LOCK] = enabled }
    }

    override suspend fun setBiometricEnabled(enabled: Boolean) {
        dataStore.edit { it[KEY_BIOMETRIC] = enabled }
    }

    override suspend fun setAutoLockSeconds(seconds: Int) {
        dataStore.edit { it[KEY_AUTO_LOCK] = seconds }
    }

    override suspend fun setHideInRecents(enabled: Boolean) {
        dataStore.edit { it[KEY_HIDE] = enabled }
    }

    // ---- PinStore

    override suspend fun readPin(): StoredPin? {
        val prefs = preferences.first()
        val salt = prefs[KEY_PIN_SALT] ?: return null
        val hash = prefs[KEY_PIN_HASH] ?: return null
        val iterations = prefs[KEY_PIN_ITERATIONS] ?: return null
        return StoredPin(decode(salt), decode(hash), iterations)
    }

    override suspend fun writePin(pin: StoredPin) {
        dataStore.edit {
            it[KEY_PIN_SALT] = encode(pin.salt)
            it[KEY_PIN_HASH] = encode(pin.hash)
            it[KEY_PIN_ITERATIONS] = pin.iterations
        }
    }

    override suspend fun clearPin() {
        dataStore.edit {
            it.remove(KEY_PIN_SALT)
            it.remove(KEY_PIN_HASH)
            it.remove(KEY_PIN_ITERATIONS)
        }
    }

    override suspend fun readAttempts(): AttemptState {
        val prefs = preferences.first()
        return AttemptState(prefs[KEY_FAILURES] ?: 0, prefs[KEY_LOCKED_UNTIL] ?: 0L)
    }

    override suspend fun writeAttempts(state: AttemptState) {
        dataStore.edit {
            it[KEY_FAILURES] = state.failures
            it[KEY_LOCKED_UNTIL] = state.lockedUntilMillis
        }
    }

    private fun encode(bytes: ByteArray): String = Base64.encodeToString(bytes, Base64.NO_WRAP)

    private fun decode(text: String): ByteArray = Base64.decode(text, Base64.NO_WRAP)

    private companion object {
        val KEY_LOCK = booleanPreferencesKey("security_lock_enabled")
        val KEY_BIOMETRIC = booleanPreferencesKey("security_biometric_enabled")
        val KEY_AUTO_LOCK = intPreferencesKey("security_auto_lock_seconds")
        val KEY_HIDE = booleanPreferencesKey("security_hide_in_recents")
        val KEY_PIN_SALT = stringPreferencesKey("security_pin_salt")
        val KEY_PIN_HASH = stringPreferencesKey("security_pin_hash")
        val KEY_PIN_ITERATIONS = intPreferencesKey("security_pin_iterations")
        val KEY_FAILURES = intPreferencesKey("security_pin_failures")
        val KEY_LOCKED_UNTIL = longPreferencesKey("security_pin_locked_until")
    }
}
