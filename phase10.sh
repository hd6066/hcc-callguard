#!/usr/bin/env bash
# HCC CALLGUARD - Phase 10 generator (Privacy & App Security).
# Run from the repo root (~/hcc-callguard) after the Phase 9 build has passed.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/domain/backup" ]; then
  echo "ERROR: Phase 9 files not found. Run phase9.sh first, inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/domain/security" ]; then
  echo "ERROR: Phase 10 already applied. Not overwriting."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

# ---- Safety gate: the previous work must be pushed and its CI build must have passed.
# Set SKIP_CI_CHECK=1 to bypass (for example when gh is not logged in).
if [ "${SKIP_CI_CHECK:-0}" != "1" ]; then
  if ! command -v gh >/dev/null 2>&1; then
    echo "ERROR: gh not found. Install it or run: SKIP_CI_CHECK=1 bash phase10.sh"; exit 1
  fi
  # The generator scripts you copied into the repo do not count as changes.
  if [ -n "$(git status --porcelain -- . ':(exclude)*.sh')" ]; then
    echo "ERROR: you have uncommitted changes. Commit and push them, wait for a green build, then retry."; exit 1
  fi
  HEAD_SHA="$(git rev-parse HEAD)"
  LAST="$(gh run list --workflow "Android Debug APK" --branch main --limit 1 \
          --json headSha,conclusion -q '.[0] | "\(.headSha) \(.conclusion)"' 2>/dev/null || true)"
  if [ "$LAST" != "$HEAD_SHA success" ]; then
    echo "ERROR: the latest build does not show success for your latest commit."
    echo "  latest commit : $HEAD_SHA"
    echo "  latest CI run : ${LAST:-unknown}"
    echo "Push your latest commit, wait for a green build (gh run watch), then run this again."
    echo "If you are sure, bypass with: SKIP_CI_CHECK=1 bash phase10.sh"
    exit 1
  fi
fi

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

PYREP='
import sys
path = sys.argv[1]
spec = sys.stdin.read()
parts = spec.split("\n@@@@\n")
if len(parts) != 2:
    sys.exit("ERROR: bad replacement spec for " + path)
old = parts[0].strip("\n")
new = parts[1].rstrip("\n")
text = open(path).read()
n = text.count(old)
if n != 1:
    sys.exit("ERROR: expected exactly 1 match in " + path + " but found " + str(n) + " for: " + old[:70])
open(path, "w").write(text.replace(old, new))
'
rep() { python3 -c "$PYREP" "$1"; }

sed -i 's/?.toIntOrNull() ?: 12$/?.toIntOrNull() ?: 13/; s/?: "0.12.0"$/?: "0.13.0"/' app/build.gradle.kts

# ================================================================ EDITS TO EXISTING FILES
rep app/src/main/AndroidManifest.xml <<'EOF'
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
@@@@
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />

    <!-- Lets the optional app lock offer fingerprint or face unlock. Normal permission, no prompt. -->
    <uses-permission android:name="android.permission.USE_BIOMETRIC" />
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
fun AppNavHost(navController: NavHostController = rememberNavController()) {
@@@@
fun AppNavHost(
    navController: NavHostController = rememberNavController(),
    startRoute: String = Routes.SPLASH
) {
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
            startDestination = Routes.SPLASH,
@@@@
            startDestination = startRoute,
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
            composable(Routes.PRIVACY) { PrivacySecurityScreen(onBack = goBack) }
@@@@
            composable(Routes.PRIVACY) {
                PrivacySecurityScreen(onBack = goBack, onOpenSetup = openSetup)
            }
EOF

rep $B/features/settings/SettingsScreen.kt <<'EOF'
subtitle = "Permissions and data on this device",
@@@@
subtitle = "App lock, permissions and your data",
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.BackupRepository
@@@@
import `in`.hariom.callguard.data.privacy.DataManagementRepositoryImpl
import `in`.hariom.callguard.data.security.SecurityRepositoryImpl
import `in`.hariom.callguard.domain.repository.BackupRepository
import `in`.hariom.callguard.domain.repository.DataManagementRepository
import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.security.Pepper
import `in`.hariom.callguard.domain.security.PinStore
import `in`.hariom.callguard.security.AndroidKeystorePepper
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    abstract fun bindBackupRepository(impl: BackupRepositoryImpl): BackupRepository
@@@@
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
EOF

rep README.md <<'EOF'
through Android's file picker, so no storage permission is needed. Backups are plain text
and not encrypted, and they contain no keys or passwords.
@@@@
through Android's file picker, so no storage permission is needed. Backups are plain text
and not encrypted, and they contain no keys or passwords.
**Phase 10: privacy and app security.** An optional app lock with a PIN (and fingerprint or
face unlock if your phone has it), configurable auto-lock, a screen-privacy switch that hides
the app in recent apps and blocks screenshots, a permission status dashboard, export of all
your data, and controls to delete the call history or everything. The PIN is never stored: only
a salted, slow hash that is also bound to a key in the Android Keystore, with growing delays
after wrong tries. The app lock protects opening this app; call blocking keeps working while it
is locked. The database is not encrypted; it is protected by Android's app sandbox.
EOF

rep CHANGELOG.md <<'EOF'
## [0.12.0] - Phase 9
@@@@
## [0.13.0] - Phase 10

### Added
- Optional app lock with a 4 to 8 digit PIN. The PIN is stored only as a salted PBKDF2 hash
  that is also bound to a non-exportable Android Keystore key. Weak PINs (repeated digits,
  straight runs) are refused, and wrong tries cause growing delays (30 seconds up to 15 minutes).
- Fingerprint or face unlock through Android's BiometricPrompt (strong biometrics only), with
  the PIN as fallback.
- Auto-lock after leaving the app: immediately, 30 seconds, 1, 5 or 15 minutes.
- Screen privacy switch: hides the app in recent apps and blocks screenshots.
- Permission status dashboard with shortcuts to the right Android setting.
- Your data: counts of what is stored, export of all personal data to a file, delete the call
  history, or delete everything (typed confirmation).
- USE_BIOMETRIC permission (normal, no prompt).
- Unit tests for the PIN rules, hashing, lockout, auto-lock and PIN manager.

### Notes
- The lock protects the app screens. Call blocking continues while the app is locked.
- The Room database is not encrypted. If the PIN cannot be verified (for example the Keystore key
  is lost), the only recovery is clearing the app's data in Android settings.

## [0.12.0] - Phase 9
EOF

# ================================================================ DOMAIN: security
w $B/domain/security/SecurityModels.kt <<'EOF'
package `in`.hariom.callguard.domain.security

data class SecuritySettings(
    val lockEnabled: Boolean = false,
    val biometricEnabled: Boolean = false,
    val autoLockSeconds: Int = 60,
    val hideInRecents: Boolean = false
)

object AutoLockOptions {
    /** Seconds after leaving the app, with the text shown to the user. 0 means immediately. */
    val OPTIONS: List<Pair<Int, String>> = listOf(
        0 to "Immediately",
        30 to "30 seconds",
        60 to "1 minute",
        300 to "5 minutes",
        900 to "15 minutes"
    )
}

class StoredPin(val salt: ByteArray, val hash: ByteArray, val iterations: Int)

data class AttemptState(val failures: Int, val lockedUntilMillis: Long)

/** Adds a secret that never leaves the device on top of the PIN hash. */
interface Pepper {
    fun apply(data: ByteArray): ByteArray
}

interface PinStore {
    suspend fun readPin(): StoredPin?
    suspend fun writePin(pin: StoredPin)
    suspend fun clearPin()
    suspend fun readAttempts(): AttemptState
    suspend fun writeAttempts(state: AttemptState)
}

sealed interface VerifyResult {
    data object Success : VerifyResult
    data class Wrong(val failures: Int, val lockedUntilMillis: Long) : VerifyResult
    data class LockedOut(val untilMillis: Long) : VerifyResult
    data object NotSet : VerifyResult
    data object Error : VerifyResult
}
EOF

w $B/domain/security/PinRules.kt <<'EOF'
package `in`.hariom.callguard.domain.security

import java.security.MessageDigest
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

object PinPolicy {
    const val MIN_LENGTH = 4
    const val MAX_LENGTH = 8

    /** Returns a message for the user, or null when the PIN is acceptable. */
    fun validate(pin: String): String? = when {
        pin.length !in MIN_LENGTH..MAX_LENGTH || !pin.all { it in '0'..'9' } ->
            "Use $MIN_LENGTH to $MAX_LENGTH digits."
        pin.toSet().size == 1 -> "Do not repeat the same digit."
        isStraightRun(pin) -> "Do not use a straight run of digits such as 1234."
        else -> null
    }

    private fun isStraightRun(pin: String): Boolean {
        val steps = pin.zipWithNext { a, b -> b - a }
        return steps.all { it == 1 } || steps.all { it == -1 }
    }
}

object PinLockout {
    private const val FREE_FAILURES = 4

    fun delayMillis(failures: Int): Long = when {
        failures <= FREE_FAILURES -> 0L
        failures == 5 -> 30_000L
        failures == 6 -> 60_000L
        failures == 7 -> 300_000L
        else -> 900_000L
    }

    fun lockedUntil(failures: Int, nowMillis: Long): Long {
        val delay = delayMillis(failures)
        return if (delay == 0L) 0L else nowMillis + delay
    }

    fun triesLeftBeforeLockout(failures: Int): Int = (FREE_FAILURES + 1 - failures).coerceAtLeast(0)
}

object AutoLockPolicy {
    /** A clock that moved backwards locks, to stay on the safe side. */
    fun shouldLock(autoLockSeconds: Int, backgroundedAtMillis: Long, nowMillis: Long): Boolean {
        if (nowMillis < backgroundedAtMillis) return true
        return nowMillis - backgroundedAtMillis >= autoLockSeconds * 1000L
    }
}

object PinHasher {
    const val HASH_BITS = 256

    fun derive(pin: String, salt: ByteArray, iterations: Int): ByteArray {
        val spec = PBEKeySpec(pin.toCharArray(), salt, iterations, HASH_BITS)
        try {
            return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
        } finally {
            spec.clearPassword()
        }
    }

    fun sameBytes(a: ByteArray, b: ByteArray): Boolean = MessageDigest.isEqual(a, b)
}

/** Plain-language text for a failed unlock attempt. Null means it worked. */
fun VerifyResult.message(nowMillis: Long): String? = when (this) {
    VerifyResult.Success -> null
    is VerifyResult.Wrong ->
        if (lockedUntilMillis > nowMillis) {
            "Wrong PIN. Try again in ${secondsUntil(lockedUntilMillis, nowMillis)} seconds."
        } else {
            "Wrong PIN. ${PinLockout.triesLeftBeforeLockout(failures)} tries left before a short lockout."
        }
    is VerifyResult.LockedOut ->
        "Too many wrong tries. Try again in ${secondsUntil(untilMillis, nowMillis)} seconds."
    VerifyResult.NotSet -> "No PIN is set."
    VerifyResult.Error ->
        "Secure storage is not working. If this keeps happening, clear this app's data in Android settings."
}

private fun secondsUntil(untilMillis: Long, nowMillis: Long): Long =
    ((untilMillis - nowMillis).coerceAtLeast(0L) + 999) / 1000
EOF

w $B/domain/security/PinManager.kt <<'EOF'
package `in`.hariom.callguard.domain.security

import java.security.SecureRandom
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Sets and checks the app PIN. The PIN itself is never stored or logged. What is stored is
 * HMAC(keystore key, PBKDF2(PIN, random salt)), so copying the app's files is not enough to
 * try PINs offline. Wrong tries cause growing delays, and no guess is checked during a delay.
 */
@Singleton
class PinManager(
    private val store: PinStore,
    private val pepper: Pepper,
    private val clock: () -> Long,
    private val iterations: Int
) {
    @Inject
    constructor(store: PinStore, pepper: Pepper) : this(store, pepper, System::currentTimeMillis, DEFAULT_ITERATIONS)

    /** Returns a message when the PIN cannot be set, or null once it is stored. */
    suspend fun setPin(pin: String): String? {
        PinPolicy.validate(pin)?.let { return it }
        return try {
            val salt = ByteArray(SALT_BYTES).also { SecureRandom().nextBytes(it) }
            val hash = pepper.apply(PinHasher.derive(pin, salt, iterations))
            store.writePin(StoredPin(salt, hash, iterations))
            store.writeAttempts(AttemptState(0, 0L))
            null
        } catch (error: Exception) {
            "Secure storage is not available on this device, so a PIN cannot be set."
        }
    }

    suspend fun verify(pin: String): VerifyResult {
        val now = clock()
        val attempts = store.readAttempts()
        if (attempts.lockedUntilMillis > now) return VerifyResult.LockedOut(attempts.lockedUntilMillis)

        val stored = store.readPin() ?: return VerifyResult.NotSet
        val matches = try {
            val derived = pepper.apply(PinHasher.derive(pin, stored.salt, stored.iterations))
            PinHasher.sameBytes(derived, stored.hash)
        } catch (error: Exception) {
            return VerifyResult.Error
        }

        if (matches) {
            store.writeAttempts(AttemptState(0, 0L))
            return VerifyResult.Success
        }
        val failures = attempts.failures + 1
        val until = PinLockout.lockedUntil(failures, now)
        store.writeAttempts(AttemptState(failures, until))
        return VerifyResult.Wrong(failures, until)
    }

    /** Until when wrong tries are being refused, or 0. */
    suspend fun lockedUntil(): Long = store.readAttempts().lockedUntilMillis

    suspend fun clear() {
        store.clearPin()
        store.writeAttempts(AttemptState(0, 0L))
    }

    private companion object {
        const val DEFAULT_ITERATIONS = 120_000
        const val SALT_BYTES = 16
    }
}
EOF

w $B/domain/repository/SecurityRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.security.SecuritySettings
import kotlinx.coroutines.flow.Flow

interface SecurityRepository {
    val settings: Flow<SecuritySettings>
    suspend fun setLockEnabled(enabled: Boolean)
    suspend fun setBiometricEnabled(enabled: Boolean)
    suspend fun setAutoLockSeconds(seconds: Int)
    suspend fun setHideInRecents(enabled: Boolean)
}
EOF

w $B/domain/repository/DataManagementRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import kotlinx.coroutines.flow.Flow

data class DataCounts(
    val whitelist: Int = 0,
    val blacklist: Int = 0,
    val firewallRules: Int = 0,
    val schedules: Int = 0,
    val profiles: Int = 0,
    val history: Int = 0
)

interface DataManagementRepository {
    fun observeCounts(): Flow<DataCounts>

    /** Everything stored about the user, as JSON text. Contains no PIN data. */
    suspend fun exportPersonalData(): String

    suspend fun clearHistory()

    /** Deletes every list, rule, schedule, profile, the history and all settings, including the PIN. */
    suspend fun deleteEverything()
}
EOF

# ================================================================ DATA
w $B/data/security/SecurityRepositoryImpl.kt <<'EOF'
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
EOF

w $B/security/AndroidKeystorePepper.kt <<'EOF'
package `in`.hariom.callguard.security

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import `in`.hariom.callguard.domain.security.Pepper
import java.security.KeyStore
import javax.crypto.KeyGenerator
import javax.crypto.Mac
import javax.crypto.SecretKey
import javax.inject.Inject
import javax.inject.Singleton

/**
 * A non-exportable HMAC key held by the Android Keystore. The PIN hash is passed through it,
 * so the stored value is useless without this phone's Keystore. If the Keystore cannot be used
 * this throws and the PIN is not set, rather than silently storing a weaker value.
 */
@Singleton
class AndroidKeystorePepper @Inject constructor() : Pepper {

    override fun apply(data: ByteArray): ByteArray {
        val mac = Mac.getInstance(MAC_ALGORITHM)
        mac.init(key())
        return mac.doFinal(data)
    }

    fun deleteKey() {
        try {
            val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
            if (store.containsAlias(ALIAS)) store.deleteEntry(ALIAS)
        } catch (error: Exception) {
            // Nothing to delete or the Keystore is unavailable.
        }
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }

        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_HMAC_SHA256, PROVIDER)
        generator.init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN).build())
        return generator.generateKey()
    }

    private companion object {
        const val PROVIDER = "AndroidKeyStore"
        const val ALIAS = "hcc_callguard_pin_pepper"
        const val MAC_ALGORITHM = "HmacSHA256"
    }
}
EOF

w $B/security/BiometricAuthenticator.kt <<'EOF'
package `in`.hariom.callguard.security

import android.content.Context
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject
import javax.inject.Singleton

/** Android's own BiometricPrompt. Only strong biometrics are accepted. */
@Singleton
class BiometricAuthenticator @Inject constructor(
    @ApplicationContext private val appContext: Context
) {

    @Suppress("DEPRECATION")
    fun isAvailable(): Boolean {
        val manager = appContext.getSystemService(BiometricManager::class.java) ?: return false
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            manager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG)
        } else {
            manager.canAuthenticate()
        }
        return result == BiometricManager.BIOMETRIC_SUCCESS
    }

    /**
     * Shows the system prompt. [onSuccess] runs when it succeeds; [onFallback] runs when the user
     * chooses the PIN or the prompt ends without success. Call it while the app is on screen.
     */
    fun authenticate(
        context: Context,
        title: String,
        negativeText: String,
        onSuccess: () -> Unit,
        onFallback: () -> Unit
    ) {
        val executor = context.mainExecutor
        val builder = BiometricPrompt.Builder(context)
            .setTitle(title)
            .setNegativeButton(negativeText, executor) { _, _ -> onFallback() }
            .setConfirmationRequired(false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
        }
        builder.build().authenticate(
            CancellationSignal(),
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult?) {
                    onSuccess()
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                    onFallback()
                }
            }
        )
    }
}
EOF

w $B/security/AppLockController.kt <<'EOF'
package `in`.hariom.callguard.security

import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.security.AutoLockPolicy
import `in`.hariom.callguard.domain.security.PinManager
import `in`.hariom.callguard.domain.security.SecuritySettings
import `in`.hariom.callguard.domain.security.VerifyResult
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn

/**
 * Whether the app screens may be shown right now. The unlocked state lives only in memory, so
 * a new start of the app always asks again. This protects opening the app; call screening runs
 * in separate services and is not affected.
 */
@Singleton
class AppLockController @Inject constructor(
    private val repository: SecurityRepository,
    private val pinManager: PinManager
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    /** Null until the saved settings have been read. */
    val settings: StateFlow<SecuritySettings?> =
        repository.settings.stateIn(scope, SharingStarted.Eagerly, null)

    private val _unlocked = MutableStateFlow(false)
    val unlocked: StateFlow<Boolean> = _unlocked.asStateFlow()

    /** True once the app screens have been shown, so a later unlock can skip the splash. */
    @Volatile
    var hasShownContent: Boolean = false

    private var backgroundedAtMillis: Long? = null

    fun onBackground(nowMillis: Long) {
        backgroundedAtMillis = nowMillis
    }

    fun onForeground(nowMillis: Long) {
        val since = backgroundedAtMillis
        backgroundedAtMillis = null
        val current = settings.value ?: return
        if (current.lockEnabled && _unlocked.value && since != null &&
            AutoLockPolicy.shouldLock(current.autoLockSeconds, since, nowMillis)
        ) {
            _unlocked.value = false
        }
    }

    fun lockNow() {
        _unlocked.value = false
    }

    fun markUnlocked() {
        _unlocked.value = true
    }

    suspend fun lockedUntil(): Long = pinManager.lockedUntil()

    suspend fun unlockWithPin(pin: String): VerifyResult {
        val result = pinManager.verify(pin)
        when (result) {
            VerifyResult.Success -> markUnlocked()
            VerifyResult.NotSet -> {
                // The lock is on but no PIN exists: the saved state is broken, so do not trap the user.
                repository.setLockEnabled(false)
                repository.setBiometricEnabled(false)
                markUnlocked()
            }
            else -> Unit
        }
        return result
    }
}
EOF

w $B/data/privacy/DataManagementRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.privacy

import android.content.Context
import androidx.core.app.NotificationManagerCompat
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.work.WorkManager
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.database.CallGuardDatabase
import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.dao.ProfileDao
import `in`.hariom.callguard.database.dao.ScheduleDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.domain.backup.BackupSerializer
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.repository.BackupRepository
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.DataCounts
import `in`.hariom.callguard.domain.repository.DataManagementRepository
import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
import `in`.hariom.callguard.security.AndroidKeystorePepper
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject

@Singleton
class DataManagementRepositoryImpl @Inject constructor(
    @ApplicationContext private val context: Context,
    private val database: CallGuardDatabase,
    private val dataStore: DataStore<Preferences>,
    private val trustedDao: TrustedNumberDao,
    private val blockedDao: BlockedNumberDao,
    private val firewallDao: FirewallRuleDao,
    private val scheduleDao: ScheduleDao,
    private val profileDao: ProfileDao,
    private val blockedCalls: BlockedCallRepository,
    private val backups: BackupRepository,
    private val settings: SettingsRepository,
    private val whatsApp: WhatsAppSettingsRepository,
    private val security: SecurityRepository,
    private val pepper: AndroidKeystorePepper
) : DataManagementRepository {

    override fun observeCounts(): Flow<DataCounts> = combine(
        listOf(
            trustedDao.observeCount(),
            blockedDao.observeAll().map { it.size },
            firewallDao.observeAll().map { it.size },
            scheduleDao.observeAll().map { it.size },
            profileDao.observeAll().map { it.size },
            blockedCalls.observeTotalCount()
        )
    ) { values ->
        DataCounts(values[0], values[1], values[2], values[3], values[4], values[5])
    }

    override suspend fun exportPersonalData(): String {
        val now = System.currentTimeMillis()
        val version = runCatching {
            context.packageManager.getPackageInfo(context.packageName, 0).versionName
        }.getOrNull() ?: "unknown"

        // The same file format as a backup, so it can also be restored, plus the history and preferences.
        val root = JSONObject(BackupSerializer.toJson(backups.snapshot(), now, version))
        root.put("exportKind", "personal-data")

        val history = JSONArray()
        blockedCalls.getFiltered(BlockedCallFilter()).forEach { call ->
            history.put(
                JSONObject()
                    .put("timestamp", call.timestampMillis)
                    .put("number", call.number ?: JSONObject.NULL)
                    .put("contactName", call.contactName ?: JSONObject.NULL)
                    .put("reason", call.reason.name)
                    .put("mode", call.mode.name)
                    .put("ruleId", call.ruleId ?: JSONObject.NULL)
                    .put("ruleLabel", call.ruleLabel ?: JSONObject.NULL)
            )
        }
        root.put("blockedCalls", history)

        val whatsAppSettings = whatsApp.get()
        val securitySettings = security.settings.first()
        root.put(
            "preferences",
            JSONObject()
                .put("themeMode", settings.themeMode.first().name)
                .put("accentColor", settings.accentColor.first().name)
                .put("protectionEnabled", settings.protectionEnabled.first())
                .put(
                    "whatsApp",
                    JSONObject()
                        .put("enabled", whatsAppSettings.enabled)
                        .put("hideMessages", whatsAppSettings.hideMessages)
                        .put("declineCalls", whatsAppSettings.declineCalls)
                        .put("declineKeywords", whatsAppSettings.declineKeywords)
                )
                .put(
                    "security",
                    JSONObject()
                        .put("lockEnabled", securitySettings.lockEnabled)
                        .put("biometricEnabled", securitySettings.biometricEnabled)
                        .put("autoLockSeconds", securitySettings.autoLockSeconds)
                        .put("hideInRecents", securitySettings.hideInRecents)
                )
        )
        return root.toString(2)
    }

    override suspend fun clearHistory() {
        blockedCalls.clearAll()
    }

    override suspend fun deleteEverything() {
        withContext(Dispatchers.IO) { database.clearAllTables() }
        dataStore.edit { it.clear() }
        WorkManager.getInstance(context).cancelAllWork()
        NotificationManagerCompat.from(context).cancelAll()
        pepper.deleteKey()
    }
}
EOF

# ================================================================ UI: lock gate + lock screen
w $B/features/lock/AppLockGate.kt <<'EOF'
package `in`.hariom.callguard.features.lock

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.security.AppLockController

/**
 * Shows the app only when the lock is off or has been opened. While locked, none of the app's
 * screens are composed at all, so nothing sensitive is on the screen or in the accessibility tree.
 * [content] receives true when the screens were shown before in this session (after an unlock), so
 * the splash screen can be skipped.
 */
@Composable
fun AppLockGate(
    controller: AppLockController,
    content: @Composable (resumeAtHome: Boolean) -> Unit
) {
    val settings by controller.settings.collectAsStateWithLifecycle()
    val unlocked by controller.unlocked.collectAsStateWithLifecycle()
    val current = settings

    when {
        current == null -> Box(
            modifier = Modifier
                .fillMaxSize()
                .background(MaterialTheme.colorScheme.background)
        )

        !current.lockEnabled || unlocked -> {
            val resumeAtHome = remember { controller.hasShownContent }
            SideEffect { controller.hasShownContent = true }
            content(resumeAtHome)
        }

        else -> LockScreen(controller = controller, biometricEnabled = current.biometricEnabled)
    }
}
EOF

w $B/features/lock/LockScreen.kt <<'EOF'
package `in`.hariom.callguard.features.lock

import android.os.SystemClock
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.ViewModel
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.security.PinPolicy
import `in`.hariom.callguard.domain.security.VerifyResult
import `in`.hariom.callguard.domain.security.message
import `in`.hariom.callguard.security.AppLockController
import `in`.hariom.callguard.security.BiometricAuthenticator
import javax.inject.Inject
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@HiltViewModel
class LockViewModel @Inject constructor(
    val biometric: BiometricAuthenticator
) : ViewModel()

@Composable
fun LockScreen(
    controller: AppLockController,
    biometricEnabled: Boolean,
    viewModel: LockViewModel = hiltViewModel()
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var pin by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }
    var lockedUntilMillis by remember { mutableStateOf(0L) }
    var secondsLeft by remember { mutableStateOf(0L) }
    var biometricTried by rememberSaveable { mutableStateOf(false) }
    val biometricUsable = biometricEnabled && viewModel.biometric.isAvailable()

    fun showBiometric() {
        viewModel.biometric.authenticate(
            context = context,
            title = "Unlock HCC CALLGUARD",
            negativeText = "Use PIN",
            onSuccess = { controller.markUnlocked() },
            onFallback = { }
        )
    }

    // A lockout from earlier tries survives closing the app.
    LaunchedEffect(Unit) {
        val until = controller.lockedUntil()
        val remaining = until - System.currentTimeMillis()
        if (remaining > 0) {
            lockedUntilMillis = SystemClock.elapsedRealtime() + remaining
        }
    }

    LaunchedEffect(lockedUntilMillis) {
        while (true) {
            val remaining = lockedUntilMillis - SystemClock.elapsedRealtime()
            secondsLeft = if (remaining > 0) (remaining + 999) / 1000 else 0
            if (remaining <= 0) break
            delay(500)
        }
    }

    LaunchedEffect(biometricUsable) {
        if (biometricUsable && !biometricTried) {
            biometricTried = true
            showBiometric()
        }
    }

    fun submit() {
        if (secondsLeft > 0 || pin.length < PinPolicy.MIN_LENGTH) return
        val entered = pin
        scope.launch {
            val result = controller.unlockWithPin(entered)
            pin = ""
            val now = System.currentTimeMillis()
            error = result.message(now)
            val waitUntil = when (result) {
                is VerifyResult.Wrong -> result.lockedUntilMillis
                is VerifyResult.LockedOut -> result.untilMillis
                else -> 0L
            }
            if (waitUntil > now) {
                lockedUntilMillis = SystemClock.elapsedRealtime() + (waitUntil - now)
            }
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background),
        contentAlignment = Alignment.Center
    ) {
        Column(
            modifier = Modifier
                .verticalScroll(rememberScrollState())
                .padding(32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(88.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.primaryContainer),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Filled.Lock,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.size(40.dp)
                )
            }
            Text("HCC CALLGUARD is locked", style = MaterialTheme.typography.headlineMedium)
            Text(
                text = "Call blocking keeps working while the app is locked.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )

            OutlinedTextField(
                value = pin,
                onValueChange = { pin = it.filter { c -> c in '0'..'9' }.take(PinPolicy.MAX_LENGTH) },
                label = { Text("PIN") },
                singleLine = true,
                enabled = secondsLeft == 0L,
                visualTransformation = PasswordVisualTransformation(),
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.NumberPassword,
                    imeAction = ImeAction.Done
                ),
                keyboardActions = KeyboardActions(onDone = { submit() }),
                isError = error != null,
                modifier = Modifier.fillMaxWidth()
            )

            if (secondsLeft > 0) {
                Text(
                    text = "Too many wrong tries. Try again in $secondsLeft seconds.",
                    color = MaterialTheme.colorScheme.error,
                    style = MaterialTheme.typography.bodyMedium
                )
            } else {
                error?.let {
                    Text(text = it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodyMedium)
                }
            }

            Button(
                onClick = { submit() },
                enabled = secondsLeft == 0L && pin.length >= PinPolicy.MIN_LENGTH,
                modifier = Modifier.fillMaxWidth()
            ) { Text("Unlock") }

            if (biometricUsable) {
                OutlinedButton(onClick = { showBiometric() }, modifier = Modifier.fillMaxWidth()) {
                    Text("Use fingerprint or face")
                }
            }
        }
    }
}
EOF

# ================================================================ UI: privacy and security screen
w $B/features/privacy/SecurityViewModels.kt <<'EOF'
package `in`.hariom.callguard.features.privacy

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.app.NotificationManagerCompat
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.data.backup.BackupFileManager
import `in`.hariom.callguard.data.update.ApkInstaller
import `in`.hariom.callguard.domain.model.ScreeningRoleStatus
import `in`.hariom.callguard.domain.repository.DataCounts
import `in`.hariom.callguard.domain.repository.DataManagementRepository
import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.security.PinManager
import `in`.hariom.callguard.domain.security.PinPolicy
import `in`.hariom.callguard.domain.security.SecuritySettings
import `in`.hariom.callguard.domain.security.VerifyResult
import `in`.hariom.callguard.domain.security.message
import `in`.hariom.callguard.permissions.NotificationAccessChecker
import `in`.hariom.callguard.permissions.PermissionChecker
import `in`.hariom.callguard.security.AppLockController
import `in`.hariom.callguard.security.BiometricAuthenticator
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class SecurityViewModel @Inject constructor(
    private val repository: SecurityRepository,
    private val pinManager: PinManager,
    private val appLock: AppLockController,
    private val biometric: BiometricAuthenticator
) : ViewModel() {

    val settings: StateFlow<SecuritySettings> = repository.settings
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SecuritySettings())

    fun biometricAvailable(): Boolean = biometric.isAvailable()

    /** Returns a message when the lock could not be turned on, or null once it is on. */
    suspend fun enableLock(pin: String, confirm: String): String? {
        if (pin != confirm) return "The two PINs do not match."
        pinManager.setPin(pin)?.let { return it }
        repository.setLockEnabled(true)
        appLock.markUnlocked()
        return null
    }

    suspend fun changePin(current: String, pin: String, confirm: String): String? {
        val check = pinManager.verify(current)
        check.message(System.currentTimeMillis())?.let { return it }
        if (pin != confirm) return "The two new PINs do not match."
        return pinManager.setPin(pin)
    }

    suspend fun disableLock(current: String): String? {
        val check = pinManager.verify(current)
        check.message(System.currentTimeMillis())?.let { return it }
        repository.setLockEnabled(false)
        repository.setBiometricEnabled(false)
        pinManager.clear()
        return null
    }

    fun authenticateBiometric(context: Context, onSuccess: () -> Unit) {
        biometric.authenticate(
            context = context,
            title = "Turn on fingerprint or face unlock",
            negativeText = "Cancel",
            onSuccess = onSuccess,
            onFallback = { }
        )
    }

    fun setBiometricEnabled(enabled: Boolean) {
        viewModelScope.launch { repository.setBiometricEnabled(enabled) }
    }

    fun setAutoLock(seconds: Int) {
        viewModelScope.launch { repository.setAutoLockSeconds(seconds) }
    }

    fun setHideInRecents(enabled: Boolean) {
        viewModelScope.launch { repository.setHideInRecents(enabled) }
    }

    fun lockNow() = appLock.lockNow()

    val pinRulesHint: String = "Use ${PinPolicy.MIN_LENGTH} to ${PinPolicy.MAX_LENGTH} digits."
}

enum class PermissionId { CONTACTS, CALL_SCREENING, NOTIFICATION_ACCESS, NOTIFICATIONS, INSTALL_UPDATES }

data class PermissionItem(
    val id: PermissionId,
    val title: String,
    val purpose: String,
    val granted: Boolean
)

@HiltViewModel
class PermissionStatusViewModel @Inject constructor(
    @ApplicationContext private val context: Context,
    private val permissions: PermissionChecker,
    private val notificationAccess: NotificationAccessChecker,
    private val installer: ApkInstaller
) : ViewModel() {

    private val _items = MutableStateFlow(compute())
    val items: StateFlow<List<PermissionItem>> = _items.asStateFlow()

    fun refresh() {
        _items.value = compute()
    }

    fun unknownSourcesIntent(): Intent = installer.unknownSourcesIntent()

    private fun compute(): List<PermissionItem> = listOf(
        PermissionItem(
            PermissionId.CONTACTS,
            "Contacts",
            "Lets Strict mode tell saved contacts from unknown callers. Read on this device only.",
            permissions.isContactsGranted()
        ),
        PermissionItem(
            PermissionId.CALL_SCREENING,
            "Call screening app",
            "Android only passes incoming calls to the app you choose as call screening app.",
            permissions.screeningRoleStatus() == ScreeningRoleStatus.HELD
        ),
        PermissionItem(
            PermissionId.NOTIFICATION_ACCESS,
            "Notification access",
            "Only needed for the optional WhatsApp feature. Only WhatsApp notifications are looked at.",
            notificationAccess.isEnabled()
        ),
        PermissionItem(
            PermissionId.NOTIFICATIONS,
            "Notifications",
            "Lets the app tell you when Strict protection is paused.",
            NotificationManagerCompat.from(context).areNotificationsEnabled()
        ),
        PermissionItem(
            PermissionId.INSTALL_UPDATES,
            "Install updates",
            "Needed only to install an app update you chose to download.",
            installer.canInstall()
        )
    )
}

@HiltViewModel
class DataViewModel @Inject constructor(
    private val repository: DataManagementRepository,
    private val files: BackupFileManager
) : ViewModel() {

    val counts: StateFlow<DataCounts> = repository.observeCounts()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), DataCounts())

    suspend fun exportTo(uri: Uri): Boolean = files.writeText(uri, repository.exportPersonalData())

    suspend fun clearHistory() = repository.clearHistory()

    suspend fun deleteEverything() = repository.deleteEverything()
}
EOF

w $B/features/privacy/PinDialog.kt <<'EOF'
package `in`.hariom.callguard.features.privacy

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.domain.security.PinPolicy
import kotlinx.coroutines.launch

/**
 * Asks for one or more PINs. [onSubmit] gets the entered values and returns a message to show,
 * or null when it worked. The entered digits are kept only in this dialog's memory.
 */
@Composable
fun PinDialog(
    title: String,
    fieldLabels: List<String>,
    confirmLabel: String,
    hint: String? = null,
    onSubmit: suspend (List<String>) -> String?,
    onDismiss: () -> Unit
) {
    val scope = rememberCoroutineScope()
    val values = remember { mutableStateListOf<String>().apply { repeat(fieldLabels.size) { add("") } } }
    var error by remember { mutableStateOf<String?>(null) }
    var working by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = { if (!working) onDismiss() },
        title = { Text(title) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                if (hint != null) {
                    Text(hint, style = MaterialTheme.typography.bodyMedium)
                }
                fieldLabels.forEachIndexed { index, label ->
                    OutlinedTextField(
                        value = values[index],
                        onValueChange = {
                            values[index] = it.filter { c -> c in '0'..'9' }.take(PinPolicy.MAX_LENGTH)
                            error = null
                        },
                        label = { Text(label) },
                        singleLine = true,
                        visualTransformation = PasswordVisualTransformation(),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
                error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            }
        },
        confirmButton = {
            TextButton(
                enabled = !working && values.all { it.length >= PinPolicy.MIN_LENGTH },
                onClick = {
                    working = true
                    scope.launch {
                        val problem = onSubmit(values.toList())
                        working = false
                        if (problem == null) onDismiss() else error = problem
                    }
                }
            ) { Text(confirmLabel) }
        },
        dismissButton = { TextButton(onClick = onDismiss, enabled = !working) { Text("Cancel") } }
    )
}
EOF

w $B/features/privacy/PrivacySecurityScreen.kt <<'EOF'
@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.privacy

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.security.AutoLockOptions
import `in`.hariom.callguard.permissions.SettingsIntents
import `in`.hariom.callguard.permissions.startSettingsIntent
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import `in`.hariom.callguard.ui.components.findActivity
import `in`.hariom.callguard.ui.theme.StatusAmber
import `in`.hariom.callguard.ui.theme.StatusGreen
import java.time.LocalDate
import kotlinx.coroutines.launch

private enum class PinAction { ENABLE, CHANGE, DISABLE }

private fun toast(context: Context, text: String) =
    Toast.makeText(context, text, Toast.LENGTH_LONG).show()

@Composable
fun PrivacySecurityScreen(
    onBack: () -> Unit,
    onOpenSetup: () -> Unit = {},
    securityViewModel: SecurityViewModel = hiltViewModel(),
    permissionViewModel: PermissionStatusViewModel = hiltViewModel(),
    dataViewModel: DataViewModel = hiltViewModel()
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val settings by securityViewModel.settings.collectAsStateWithLifecycle()
    val permissionItems by permissionViewModel.items.collectAsStateWithLifecycle()
    val counts by dataViewModel.counts.collectAsStateWithLifecycle()

    var pinAction by remember { mutableStateOf<PinAction?>(null) }
    var confirmHistory by remember { mutableStateOf(false) }
    var confirmDeleteAll by remember { mutableStateOf(false) }
    var typedConfirmation by remember { mutableStateOf("") }

    OnActivityResume { permissionViewModel.refresh() }

    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                toast(context, if (dataViewModel.exportTo(uri)) "Your data was exported" else "The export failed")
            }
        }
    }

    val declaredPermissions = remember {
        runCatching {
            context.packageManager
                .getPackageInfo(context.packageName, PackageManager.GET_PERMISSIONS)
                .requestedPermissions
                ?.toList()
        }.getOrNull().orEmpty()
    }

    ScreenScaffold(title = "Privacy & Security", onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // ---------------------------------------------------------------- app lock
            SectionHeader("App lock")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    SwitchRow(
                        title = "Lock the app with a PIN",
                        description = "Asks for your PIN when you open the app. Call blocking " +
                            "keeps working while it is locked.",
                        checked = settings.lockEnabled,
                        onChange = { turnOn ->
                            pinAction = if (turnOn) PinAction.ENABLE else PinAction.DISABLE
                        }
                    )
                    if (settings.lockEnabled) {
                        if (securityViewModel.biometricAvailable()) {
                            SwitchRow(
                                title = "Unlock with fingerprint or face",
                                description = "Uses Android's secure biometric prompt. Your PIN " +
                                    "always works as a fallback.",
                                checked = settings.biometricEnabled,
                                onChange = { turnOn ->
                                    if (turnOn) {
                                        securityViewModel.authenticateBiometric(context) {
                                            securityViewModel.setBiometricEnabled(true)
                                        }
                                    } else {
                                        securityViewModel.setBiometricEnabled(false)
                                    }
                                }
                            )
                        }
                        Text("Lock after leaving the app", style = MaterialTheme.typography.titleMedium)
                        Row(
                            modifier = Modifier.horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            AutoLockOptions.OPTIONS.forEach { (seconds, label) ->
                                FilterChip(
                                    selected = settings.autoLockSeconds == seconds,
                                    onClick = { securityViewModel.setAutoLock(seconds) },
                                    label = { Text(label) }
                                )
                            }
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            OutlinedButton(onClick = { pinAction = PinAction.CHANGE }) { Text("Change PIN") }
                            OutlinedButton(onClick = { securityViewModel.lockNow() }) { Text("Lock now") }
                        }
                    }
                    Text(
                        text = "Your PIN is never stored. Only a salted, slow hash is kept, " +
                            "tied to a key that cannot leave this phone. If you forget it, the " +
                            "only way back in is to clear this app's data in Android settings.",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }

            SectionHeader("Screen privacy")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(16.dp)) {
                    SwitchRow(
                        title = "Hide the app in recent apps",
                        description = "Blanks the app's preview and blocks screenshots and screen recording.",
                        checked = settings.hideInRecents,
                        onChange = securityViewModel::setHideInRecents
                    )
                }
            }

            // ---------------------------------------------------------------- permissions
            SectionHeader("Permission status")
            permissionItems.forEach { item ->
                PremiumCard(
                    modifier = Modifier.fillMaxWidth(),
                    containerColor = if (item.granted) {
                        MaterialTheme.colorScheme.surface
                    } else {
                        StatusAmber.copy(alpha = 0.12f)
                    }
                ) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Icon(
                                imageVector = if (item.granted) Icons.Filled.CheckCircle else Icons.Filled.Warning,
                                contentDescription = null,
                                tint = if (item.granted) StatusGreen else StatusAmber
                            )
                            Text(
                                text = item.title + if (item.granted) ": allowed" else ": not allowed",
                                style = MaterialTheme.typography.titleMedium
                            )
                        }
                        Text(
                            text = item.purpose,
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        OutlinedButton(
                            onClick = {
                                openPermissionSettings(context, item.id, permissionViewModel, onOpenSetup)
                            }
                        ) { Text(if (item.granted) "Open settings" else "Fix this") }
                    }
                }
            }

            // ---------------------------------------------------------------- data
            SectionHeader("Your data on this device")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Text("Whitelist: ${counts.whitelist}")
                    Text("Blacklist: ${counts.blacklist}")
                    Text("Firewall rules: ${counts.firewallRules}")
                    Text("Schedules: ${counts.schedules}")
                    Text("Profiles: ${counts.profiles}")
                    Text("Blocked call history: ${counts.history}")
                    Button(
                        onClick = {
                            exportLauncher.launch("hcc-callguard-my-data-${LocalDate.now()}.json")
                        },
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 8.dp)
                    ) { Text("Export all my data") }
                    OutlinedButton(
                        onClick = { confirmHistory = true },
                        enabled = counts.history > 0,
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("Delete call history") }
                    OutlinedButton(
                        onClick = {
                            typedConfirmation = ""
                            confirmDeleteAll = true
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("Delete everything") }
                }
            }

            // ---------------------------------------------------------------- facts
            SectionHeader("Privacy facts")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Fact("Everything stays on this phone. There is no account, no cloud and no analytics.")
                    Fact("Contacts and call numbers are never uploaded. Calls are checked on the device.")
                    Fact("The internet is used only when you tap Check for updates, and it contacts github.com only.")
                    Fact("The app does not read your call log or the text of any message.")
                    Fact("The database is not encrypted. It is protected by Android's app sandbox, " +
                        "and backups and exports are plain text files that you choose where to save.")
                }
            }

            SectionHeader("Declared permissions (${declaredPermissions.size})")
            PremiumCard(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    declaredPermissions.forEach {
                        Text(it.substringAfterLast('.'), style = MaterialTheme.typography.bodyMedium)
                    }
                }
            }
        }
    }

    // -------------------------------------------------------------------- dialogs
    when (pinAction) {
        PinAction.ENABLE -> PinDialog(
            title = "Set a PIN",
            fieldLabels = listOf("New PIN", "Repeat PIN"),
            confirmLabel = "Turn on",
            hint = securityViewModel.pinRulesHint + " Avoid repeated digits and straight runs like 1234.",
            onSubmit = { values -> securityViewModel.enableLock(values[0], values[1]) },
            onDismiss = { pinAction = null }
        )

        PinAction.CHANGE -> PinDialog(
            title = "Change PIN",
            fieldLabels = listOf("Current PIN", "New PIN", "Repeat new PIN"),
            confirmLabel = "Change",
            hint = securityViewModel.pinRulesHint,
            onSubmit = { values -> securityViewModel.changePin(values[0], values[1], values[2]) },
            onDismiss = { pinAction = null }
        )

        PinAction.DISABLE -> PinDialog(
            title = "Turn off app lock",
            fieldLabels = listOf("Current PIN"),
            confirmLabel = "Turn off",
            onSubmit = { values -> securityViewModel.disableLock(values[0]) },
            onDismiss = { pinAction = null }
        )

        null -> Unit
    }

    if (confirmHistory) {
        AlertDialog(
            onDismissRequest = { confirmHistory = false },
            title = { Text("Delete call history?") },
            text = { Text("All ${counts.history} blocked call records are deleted from this device. Your lists and rules are kept.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        confirmHistory = false
                        scope.launch {
                            dataViewModel.clearHistory()
                            toast(context, "Call history deleted")
                        }
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { confirmHistory = false }) { Text("Cancel") } }
        )
    }

    if (confirmDeleteAll) {
        AlertDialog(
            onDismissRequest = { confirmDeleteAll = false },
            title = { Text("Delete everything?") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(
                        "This deletes your whitelist, blacklist, firewall rules, schedules, " +
                            "profiles, call history, all settings and the app PIN. The app " +
                            "closes and starts like new. This cannot be undone. Export your " +
                            "data first if you may need it."
                    )
                    OutlinedTextField(
                        value = typedConfirmation,
                        onValueChange = { typedConfirmation = it },
                        label = { Text("Type DELETE to confirm") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Text),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            },
            confirmButton = {
                TextButton(
                    enabled = typedConfirmation.trim() == "DELETE",
                    onClick = {
                        confirmDeleteAll = false
                        scope.launch {
                            dataViewModel.deleteEverything()
                            toast(context, "Everything was deleted. Open the app again to start over.")
                            context.findActivity()?.finishAffinity()
                        }
                    }
                ) { Text("Delete everything") }
            },
            dismissButton = { TextButton(onClick = { confirmDeleteAll = false }) { Text("Cancel") } }
        )
    }
}

private fun openPermissionSettings(
    context: Context,
    id: PermissionId,
    viewModel: PermissionStatusViewModel,
    onOpenSetup: () -> Unit
) {
    val appDetails = SettingsIntents.appDetails(context)
    when (id) {
        PermissionId.CONTACTS -> context.startSettingsIntent(appDetails)
        PermissionId.CALL_SCREENING -> onOpenSetup()
        PermissionId.NOTIFICATION_ACCESS ->
            context.startSettingsIntent(SettingsIntents.notificationListenerSettings(), appDetails)
        PermissionId.NOTIFICATIONS -> context.startSettingsIntent(
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
            appDetails
        )
        PermissionId.INSTALL_UPDATES -> context.startSettingsIntent(viewModel.unknownSourcesIntent(), appDetails)
    }
}

@Composable
private fun SwitchRow(
    title: String,
    description: String,
    checked: Boolean,
    onChange: (Boolean) -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .toggleable(value = checked, role = Role.Switch, onValueChange = onChange),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, style = MaterialTheme.typography.titleMedium)
            Text(
                text = description,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        Switch(checked = checked, onCheckedChange = null)
    }
}

@Composable
private fun Fact(text: String) {
    Text(text = text, style = MaterialTheme.typography.bodyMedium)
}
EOF

# ================================================================ MAIN ACTIVITY
w $B/MainActivity.kt <<'EOF'
package `in`.hariom.callguard

import android.graphics.Color
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.lifecycleScope
import dagger.hilt.android.AndroidEntryPoint
import `in`.hariom.callguard.features.lock.AppLockGate
import `in`.hariom.callguard.navigation.AppNavHost
import `in`.hariom.callguard.navigation.Routes
import `in`.hariom.callguard.security.AppLockController
import `in`.hariom.callguard.ui.MainViewModel
import `in`.hariom.callguard.ui.theme.CallGuardTheme
import `in`.hariom.callguard.ui.theme.useDarkTheme
import javax.inject.Inject
import kotlinx.coroutines.launch

@AndroidEntryPoint
class MainActivity : ComponentActivity() {

    private val viewModel: MainViewModel by viewModels()

    @Inject
    lateinit var appLock: AppLockController

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // "Hide the app in recent apps": also blocks screenshots and screen recording.
        lifecycleScope.launch {
            appLock.settings.collect { settings ->
                if (settings?.hideInRecents == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
            }
        }

        setContent {
            val themeMode by viewModel.themeMode.collectAsStateWithLifecycle()
            val accent by viewModel.accentColor.collectAsStateWithLifecycle()
            val darkTheme = themeMode.useDarkTheme()

            DisposableEffect(darkTheme) {
                enableEdgeToEdge(
                    statusBarStyle = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { darkTheme },
                    navigationBarStyle = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { darkTheme }
                )
                onDispose { }
            }

            CallGuardTheme(themeMode = themeMode, accent = accent) {
                AppLockGate(controller = appLock) { resumeAtHome ->
                    AppNavHost(
                        startRoute = if (resumeAtHome) Routes.DASHBOARD else Routes.SPLASH
                    )
                }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        appLock.onForeground(System.currentTimeMillis())
    }

    override fun onStop() {
        // Turning the phone must not count as leaving the app.
        if (!isChangingConfigurations) appLock.onBackground(System.currentTimeMillis())
        super.onStop()
    }
}
EOF

# ================================================================ TESTS
w $T/domain/security/PinRulesTest.kt <<'EOF'
package `in`.hariom.callguard.domain.security

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PinRulesTest {

    @Test
    fun goodPins_areAccepted() {
        listOf("4829", "1357", "135790", "90817263").forEach { assertNull(it, PinPolicy.validate(it)) }
    }

    @Test
    fun badLengthOrCharacters_areRefused() {
        listOf("", "123", "123456789", "12a4", "12 4", "١٢٣٤").forEach {
            assertNotNull("should refuse \"$it\"", PinPolicy.validate(it))
        }
    }

    @Test
    fun repeatedDigitsAndStraightRuns_areRefused() {
        listOf("0000", "1111", "999999", "1234", "4321", "123456", "98765432").forEach {
            assertNotNull("should refuse $it", PinPolicy.validate(it))
        }
        assertNull(PinPolicy.validate("1243"))
    }

    @Test
    fun lockoutGrowsWithWrongTries() {
        assertEquals(0L, PinLockout.delayMillis(1))
        assertEquals(0L, PinLockout.delayMillis(4))
        assertEquals(30_000L, PinLockout.delayMillis(5))
        assertEquals(60_000L, PinLockout.delayMillis(6))
        assertEquals(300_000L, PinLockout.delayMillis(7))
        assertEquals(900_000L, PinLockout.delayMillis(8))
        assertEquals(900_000L, PinLockout.delayMillis(50))
    }

    @Test
    fun lockedUntil_isNowPlusDelay_orZero() {
        assertEquals(0L, PinLockout.lockedUntil(3, 1_000L))
        assertEquals(31_000L, PinLockout.lockedUntil(5, 1_000L))
    }

    @Test
    fun triesLeft_countsDownToTheLockout() {
        assertEquals(4, PinLockout.triesLeftBeforeLockout(1))
        assertEquals(1, PinLockout.triesLeftBeforeLockout(4))
        assertEquals(0, PinLockout.triesLeftBeforeLockout(5))
        assertEquals(0, PinLockout.triesLeftBeforeLockout(9))
    }

    @Test
    fun autoLock_waitsForTheChosenTime() {
        val left = 1_000L
        assertTrue(AutoLockPolicy.shouldLock(0, left, left))
        assertFalse(AutoLockPolicy.shouldLock(30, left, left + 29_999))
        assertTrue(AutoLockPolicy.shouldLock(30, left, left + 30_000))
        assertFalse(AutoLockPolicy.shouldLock(300, left, left + 120_000))
    }

    @Test
    fun autoLock_locksWhenTheClockWentBackwards() {
        assertTrue(AutoLockPolicy.shouldLock(900, 10_000L, 5_000L))
    }

    @Test
    fun hashing_isRepeatable_saltedAndSensitiveToEveryDigit() {
        val salt = ByteArray(16) { it.toByte() }
        val other = ByteArray(16) { (it + 1).toByte() }
        val a = PinHasher.derive("4829", salt, 1_000)
        assertEquals(32, a.size)
        assertTrue(PinHasher.sameBytes(a, PinHasher.derive("4829", salt, 1_000)))
        assertFalse(PinHasher.sameBytes(a, PinHasher.derive("4828", salt, 1_000)))
        assertFalse(PinHasher.sameBytes(a, PinHasher.derive("4829", other, 1_000)))
        assertFalse(PinHasher.sameBytes(a, PinHasher.derive("4829", salt, 1_001)))
    }

    @Test
    fun messages_tellTheUserWhatHappened() {
        val now = 100_000L
        assertNull(VerifyResult.Success.message(now))
        assertTrue(VerifyResult.Wrong(2, 0L).message(now)!!.contains("3 tries left"))
        assertTrue(VerifyResult.Wrong(5, now + 30_000).message(now)!!.contains("30 seconds"))
        assertTrue(VerifyResult.LockedOut(now + 61_000).message(now)!!.contains("61 seconds"))
        assertTrue(VerifyResult.Error.message(now)!!.contains("clear this app's data"))
    }
}
EOF

w $T/domain/security/PinManagerTest.kt <<'EOF'
package `in`.hariom.callguard.domain.security

import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PinManagerTest {

    private class FakeStore : PinStore {
        var pin: StoredPin? = null
        var attempts = AttemptState(0, 0L)
        override suspend fun readPin() = pin
        override suspend fun writePin(pin: StoredPin) {
            this.pin = pin
        }
        override suspend fun clearPin() {
            pin = null
        }
        override suspend fun readAttempts() = attempts
        override suspend fun writeAttempts(state: AttemptState) {
            attempts = state
        }
    }

    /** XORs with a fixed byte: different from the identity, and cheap. */
    private class FakePepper(var broken: Boolean = false) : Pepper {
        override fun apply(data: ByteArray): ByteArray {
            if (broken) throw IllegalStateException("keystore unavailable")
            return ByteArray(data.size) { (data[it].toInt() xor 0x5A).toByte() }
        }
    }

    private class Setup(
        val store: FakeStore = FakeStore(),
        val pepper: FakePepper = FakePepper(),
        var now: Long = 1_000_000L
    ) {
        val manager = PinManager(store, pepper, { now }, 1_000)
    }

    private fun run(block: suspend () -> Unit) = runBlocking { block() }

    @Test
    fun aValidPin_isStored_withoutTheDigits() = run {
        val s = Setup()
        assertNull(s.manager.setPin("4829"))
        val stored = s.store.pin!!
        assertEquals(16, stored.salt.size)
        assertEquals(32, stored.hash.size)
        assertFalse(stored.hash.contentEquals("4829".toByteArray()))
    }

    @Test
    fun weakOrMalformedPins_areRefusedAndNothingIsStored() = run {
        val s = Setup()
        assertNotNull(s.manager.setPin("1234"))
        assertNotNull(s.manager.setPin("12"))
        assertNull(s.store.pin)
    }

    @Test
    fun theRightPin_unlocks_andClearsEarlierFailures() = run {
        val s = Setup()
        s.manager.setPin("4829")
        s.manager.verify("0000")
        assertEquals(VerifyResult.Success, s.manager.verify("4829"))
        assertEquals(AttemptState(0, 0L), s.store.attempts)
    }

    @Test
    fun aWrongPin_isRefused_andCounted() = run {
        val s = Setup()
        s.manager.setPin("4829")
        val result = s.manager.verify("4828") as VerifyResult.Wrong
        assertEquals(1, result.failures)
        assertEquals(0L, result.lockedUntilMillis)
    }

    @Test
    fun fiveWrongTries_startALockout_thatAlsoRefusesTheRightPin() = run {
        val s = Setup()
        s.manager.setPin("4829")
        repeat(4) { s.manager.verify("0001") }
        val fifth = s.manager.verify("0001") as VerifyResult.Wrong
        assertEquals(s.now + 30_000, fifth.lockedUntilMillis)

        s.now += 10_000
        assertTrue(s.manager.verify("4829") is VerifyResult.LockedOut)

        s.now += 20_001
        assertEquals(VerifyResult.Success, s.manager.verify("4829"))
    }

    @Test
    fun theDelayGrowsWithEachFurtherFailure() = run {
        val s = Setup()
        s.manager.setPin("4829")
        repeat(5) { s.manager.verify("0001") }
        s.now += 31_000
        val sixth = s.manager.verify("0001") as VerifyResult.Wrong
        assertEquals(s.now + 60_000, sixth.lockedUntilMillis)
    }

    @Test
    fun withoutAPin_thereIsNothingToVerify() = run {
        assertEquals(VerifyResult.NotSet, Setup().manager.verify("4829"))
    }

    @Test
    fun clearing_removesThePinAndTheFailures() = run {
        val s = Setup()
        s.manager.setPin("4829")
        repeat(6) { s.manager.verify("0001") }
        s.manager.clear()
        assertNull(s.store.pin)
        assertEquals(AttemptState(0, 0L), s.store.attempts)
    }

    @Test
    fun ifTheKeystoreFails_thePinIsNotSetInAWeakerWay() = run {
        val s = Setup(pepper = FakePepper(broken = true))
        assertNotNull(s.manager.setPin("4829"))
        assertNull(s.store.pin)
    }

    @Test
    fun ifTheKeystoreFailsLater_verifyReportsAnErrorInsteadOfUnlocking() = run {
        val s = Setup()
        s.manager.setPin("4829")
        s.pepper.broken = true
        assertEquals(VerifyResult.Error, s.manager.verify("4829"))
    }

    @Test
    fun aStoredHash_isBoundToThePepper() = run {
        val s = Setup()
        s.manager.setPin("4829")
        val stored = s.store.pin!!
        val withoutPepper = PinHasher.derive("4829", stored.salt, stored.iterations)
        assertFalse(withoutPepper.contentEquals(stored.hash))
    }
}
EOF

echo
echo "Phase 10 files created. Next: commit, push and watch the build."
