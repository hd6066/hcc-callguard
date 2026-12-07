#!/usr/bin/env bash
# HCC CALLGUARD - Phase 3 generator (Core Call Blocking Engine).
# Run from the repo root (~/hcc-callguard) after Phase 2 has built successfully.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/features/setup" ]; then
  echo "ERROR: Phase 2 files not found. Run this inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/domain/engine" ]; then
  echo "ERROR: Phase 3 already applied. Not overwriting."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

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

# ================================================================ EDITS TO EXISTING FILES
MANIFEST=app/src/main/AndroidManifest.xml

rep $MANIFEST <<'EOF'
    <uses-permission android:name="android.permission.READ_CONTACTS" />
@@@@
    <uses-permission android:name="android.permission.READ_CONTACTS" />

    <!-- Optional: lets the app tell you when Strict protection is paused. -->
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
EOF

sed -i 's/versionCode = 3$/versionCode = 4/; s/versionName = "0.3.0"/versionName = "0.4.0"/' app/build.gradle.kts

# ---- Room: schema v2 (backward-compatible migration, no destructive fallback)
rep $B/database/CallGuardDatabase.kt <<'EOF'
import `in`.hariom.callguard.database.entity.AppMetaEntity
@@@@
import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.database.entity.AppMetaEntity
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import `in`.hariom.callguard.database.entity.BlockedNumberEntity
import `in`.hariom.callguard.database.entity.TrustedNumberEntity
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
    entities = [AppMetaEntity::class],
    version = 1,
@@@@
    entities = [
        AppMetaEntity::class,
        TrustedNumberEntity::class,
        BlockedNumberEntity::class,
        BlockedCallEntity::class
    ],
    version = 2,
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
    abstract fun appMetaDao(): AppMetaDao
@@@@
    abstract fun appMetaDao(): AppMetaDao
    abstract fun trustedNumberDao(): TrustedNumberDao
    abstract fun blockedNumberDao(): BlockedNumberDao
    abstract fun blockedCallDao(): BlockedCallDao
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
import `in`.hariom.callguard.database.dao.AppMetaDao
@@@@
import `in`.hariom.callguard.database.CallGuardMigrations
import `in`.hariom.callguard.database.dao.AppMetaDao
import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
            .build()
@@@@
            .addMigrations(CallGuardMigrations.MIGRATION_1_2)
            .build()
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
    fun provideAppMetaDao(database: CallGuardDatabase): AppMetaDao = database.appMetaDao()
@@@@
    fun provideAppMetaDao(database: CallGuardDatabase): AppMetaDao = database.appMetaDao()

    @Provides
    fun provideTrustedNumberDao(database: CallGuardDatabase): TrustedNumberDao =
        database.trustedNumberDao()

    @Provides
    fun provideBlockedNumberDao(database: CallGuardDatabase): BlockedNumberDao =
        database.blockedNumberDao()

    @Provides
    fun provideBlockedCallDao(database: CallGuardDatabase): BlockedCallDao =
        database.blockedCallDao()
EOF

# ---- DI bindings
rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.SettingsRepository
@@@@
import `in`.hariom.callguard.data.blocked.BlockedCallRepositoryImpl
import `in`.hariom.callguard.data.contacts.ContactLookupRepositoryImpl
import `in`.hariom.callguard.data.rules.NumberRuleRepositoryImpl
import `in`.hariom.callguard.data.settings.ProtectionStateRepositoryImpl
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
import `in`.hariom.callguard.domain.repository.SettingsRepository
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    abstract fun bindSettingsRepository(impl: SettingsRepositoryImpl): SettingsRepository
@@@@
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
EOF

# ---- UI text that is no longer true now that the engine exists
rep $B/ui/components/Sections.kt <<'EOF'
                text = "Preview build: the call screening engine is not active yet. " +
                    "Your protection choice is saved, but no calls are screened or blocked.",
@@@@
                text = "Calls are screened only while protection is ON and HCC CALLGUARD is your " +
                    "call screening app. Strict mode uses your saved contacts. Smart mode blocks " +
                    "nothing until whitelist and blacklist management arrives.",
EOF

rep $B/features/privacy/PrivacySecurityScreen.kt <<'EOF'
                        text = "HCC CALLGUARD currently stores only your app preferences " +
                            "(theme, accent color and protection choice) on this device.",
@@@@
                        text = "HCC CALLGUARD stores your app preferences, your trusted and " +
                            "blocked numbers, and a list of calls it blocked. All of this stays " +
                            "on this device and is never uploaded.",
EOF

# ---- Dashboard: real counters, real recent calls, paused notice
rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
import `in`.hariom.callguard.ui.components.ReadinessCard
@@@@
import `in`.hariom.callguard.domain.model.StrictModePolicy
import `in`.hariom.callguard.ui.components.BlockedCallRow
import `in`.hariom.callguard.ui.components.ProtectionPausedCard
import `in`.hariom.callguard.ui.components.ReadinessCard
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
    viewModel: ProtectionViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()
@@@@
    viewModel: ProtectionViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel(),
    dashboardViewModel: DashboardViewModel = hiltViewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()
    val stats by dashboardViewModel.stats.collectAsStateWithLifecycle()
    val recent by dashboardViewModel.recent.collectAsStateWithLifecycle()
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
            ReadinessCard(readiness = readiness, onClick = onOpenSetup)
@@@@
            ReadinessCard(readiness = readiness, onClick = onOpenSetup)

            if (StrictModePolicy.isPausedByMissingContacts(state.enabled, state.mode, readiness)) {
                ProtectionPausedCard(onOpenSetup = onOpenSetup)
            }
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
            // No blocking engine exists yet, so these counters are genuinely zero.
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                StatCard(value = "0", label = "Blocked today", modifier = Modifier.weight(1f))
                StatCard(value = "0", label = "Total blocked", modifier = Modifier.weight(1f))
                StatCard(value = "0", label = "Trusted", modifier = Modifier.weight(1f))
            }
@@@@
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                StatCard(
                    value = stats.blockedToday.toString(),
                    label = "Blocked today",
                    modifier = Modifier.weight(1f)
                )
                StatCard(
                    value = stats.totalBlocked.toString(),
                    label = "Total blocked",
                    modifier = Modifier.weight(1f)
                )
                StatCard(
                    value = stats.trusted.toString(),
                    label = "Trusted",
                    modifier = Modifier.weight(1f)
                )
            }
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
            PremiumCard {
                EmptyState(
                    icon = Icons.Filled.Block,
                    title = "No blocked calls yet",
                    description = "Blocked calls will appear here with the reason and the rule " +
                        "that caused each decision."
                )
@@@@
            PremiumCard {
                if (recent.isEmpty()) {
                    EmptyState(
                        icon = Icons.Filled.Block,
                        title = "No blocked calls yet",
                        description = "Blocked calls will appear here with the reason and the " +
                            "rule that caused each decision."
                    )
                } else {
                    recent.forEach { call -> BlockedCallRow(call = call) }
                }
EOF

rep $B/features/protection/ProtectionScreen.kt <<'EOF'
import `in`.hariom.callguard.ui.components.ReadinessCard
@@@@
import `in`.hariom.callguard.domain.model.StrictModePolicy
import `in`.hariom.callguard.ui.components.ProtectionPausedCard
import `in`.hariom.callguard.ui.components.ReadinessCard
EOF

rep $B/features/protection/ProtectionScreen.kt <<'EOF'
            ReadinessCard(readiness = readiness, onClick = onOpenSetup)
@@@@
            ReadinessCard(readiness = readiness, onClick = onOpenSetup)

            if (StrictModePolicy.isPausedByMissingContacts(state.enabled, state.mode, readiness)) {
                ProtectionPausedCard(onOpenSetup = onOpenSetup)
            }
EOF

rep README.md <<'EOF'
**Phase 2: permissions and call screening setup.** A setup wizard requests Contacts access
and the Android call screening role, and a readiness indicator shows what is missing.
All 14 screens exist, with bottom navigation, Dark / Light / System themes and a
selectable accent color. The only dangerous permission requested is READ_CONTACTS.
@@@@
**Phase 3: core call blocking engine.** HCC CALLGUARD is an Android call screening service.
Strict mode blocks identifiable callers that are not saved in Contacts and not trusted;
blacklisted numbers are blocked in every mode. If Contacts access is missing, Strict
protection pauses instead of blocking everyone. A setup wizard requests Contacts access and
the call screening role. All 14 screens exist, with bottom navigation, Dark / Light / System
themes and a selectable accent color. Dangerous permission requested: READ_CONTACTS.
EOF

rep README.md <<'EOF'
**Call blocking is not implemented yet.** The protection switch and mode (Strict / Smart)
are saved as preferences, but no calls are screened or blocked. Whitelist, blacklist,
firewall, automation, history, analytics and backup screens show empty states until
their phases are built.
@@@@
Hidden or invalid numbers are always allowed for now. Smart mode has no rules to apply
until whitelist and blacklist management is built (Phase 4); the trusted and blocked number
tables exist but are empty. Firewall, automation, analytics and backup screens show empty
states until their phases are built.
EOF

rep CHANGELOG.md <<'EOF'
## [0.3.0] - Phase 2
@@@@
## [0.4.0] - Phase 3

### Added
- Real call screening: `HccCallScreeningService` decides locally with `CallDecisionEngine`.
- Strict mode: allows saved contacts and trusted numbers, blocks other identifiable numbers.
- Blacklisted numbers are blocked even when saved. Protection OFF allows every call.
- Missing Contacts permission pauses Strict protection (calls are allowed) and shows an
  in-app notice plus an optional notification.
- Hidden, restricted and invalid numbers are allowed safely.
- `PhoneNumberNormalizer` with careful matching (no loose suffix matching between two
  national-format numbers).
- Duplicate-callback protection, a 3 second decision timeout and fail-open error handling.
- Room schema v2 (trusted_numbers, blocked_numbers, blocked_calls) with a real migration.
- Dashboard counters, recent blocked calls and a basic blocked-call list are now real.
- Unit tests for the normalizer, the decision engine, the duplicate guard and the pause rule.

### Notes
- Blocked calls are rejected without ringing. Android may still add them to the system call log.
- Trusted and blocked number tables are empty until Phase 4 adds management screens.

## [0.3.0] - Phase 2
EOF

# ================================================================ DOMAIN
w $B/domain/model/NormalizedNumber.kt <<'EOF'
package `in`.hariom.callguard.domain.model

sealed interface NormalizedNumber {

    /** A usable number. [digits] holds digits only; [hasPlus] marks international format. */
    data class Valid(val digits: String, val hasPlus: Boolean) : NormalizedNumber {
        val canonical: String
            get() = if (hasPlus) "+$digits" else digits

        /** Short key used only to find candidates in the database. */
        val matchKey: String
            get() = digits.trimStart('0').takeLast(NormalizedNumber.MATCH_KEY_LENGTH)
    }

    /** No number was provided: private, restricted or unavailable caller ID. */
    data object Hidden : NormalizedNumber

    /** A value was provided but it is not a phone number. */
    data object Invalid : NormalizedNumber

    companion object {
        const val MATCH_KEY_LENGTH = 7
    }
}
EOF

w $B/domain/number/PhoneNumberNormalizer.kt <<'EOF'
package `in`.hariom.callguard.domain.number

import `in`.hariom.callguard.domain.model.NormalizedNumber

object PhoneNumberNormalizer {

    private const val MIN_DIGITS = 3
    private const val MAX_DIGITS = 15
    private const val MIN_SUFFIX_MATCH_DIGITS = 7

    private val IGNORED_CHARS: Set<Char> = setOf(
        '-', '.', '(', ')', '/',
        '\u200E', '\u200F',
        '\u202A', '\u202B', '\u202C', '\u202D', '\u202E',
        '\u2066', '\u2067', '\u2068', '\u2069'
    )

    fun normalize(raw: String?): NormalizedNumber {
        if (raw == null) return NormalizedNumber.Hidden
        val cleaned = raw.filterNot { it.isWhitespace() || it in IGNORED_CHARS }
        if (cleaned.isEmpty()) return NormalizedNumber.Hidden

        var hasPlus = cleaned.startsWith("+")
        var body = if (hasPlus) cleaned.substring(1) else cleaned
        if (!hasPlus && body.startsWith("00") && body.length > 2) {
            hasPlus = true
            body = body.substring(2)
        }

        if (body.isEmpty() || !body.all { it in '0'..'9' }) return NormalizedNumber.Invalid
        if (body.length !in MIN_DIGITS..MAX_DIGITS) return NormalizedNumber.Invalid
        return NormalizedNumber.Valid(digits = body, hasPlus = hasPlus)
    }

    /**
     * Conservative comparison:
     * - two international numbers must match exactly;
     * - a national number matches an international one only when it is a suffix of it
     *   with at least 7 digits;
     * - two national numbers must be equal (leading zeros ignored).
     */
    fun areSameNumber(a: NormalizedNumber.Valid, b: NormalizedNumber.Valid): Boolean {
        if (a.hasPlus && b.hasPlus) return a.digits == b.digits

        val na = a.digits.trimStart('0')
        val nb = b.digits.trimStart('0')
        if (na.isEmpty() || nb.isEmpty()) return false
        if (na == nb) return true

        val aIsShorter = na.length <= nb.length
        val shorter = if (aIsShorter) na else nb
        val longer = if (aIsShorter) nb else na
        val longerIsInternational = if (aIsShorter) b.hasPlus else a.hasPlus
        return longerIsInternational &&
            shorter.length >= MIN_SUFFIX_MATCH_DIGITS &&
            longer.endsWith(shorter)
    }
}
EOF

w $B/domain/model/CallDecision.kt <<'EOF'
package `in`.hariom.callguard.domain.model

enum class CallAction {
    ALLOW,
    BLOCK
}

enum class DecisionReason {
    PROTECTION_OFF,
    NOT_INCOMING_CALL,
    HIDDEN_NUMBER,
    INVALID_NUMBER,
    BLACKLISTED,
    TRUSTED_NUMBER,
    SAVED_CONTACT,
    UNSAVED_STRICT,
    SMART_NO_RULE_MATCHED,
    CONTACTS_PERMISSION_MISSING,
    LOOKUP_ERROR,
    SCREENING_TIMEOUT,
    INTERNAL_ERROR;

    companion object {
        fun fromName(name: String?): DecisionReason =
            entries.firstOrNull { it.name == name } ?: INTERNAL_ERROR
    }
}

data class CallDecision(
    val action: CallAction,
    val reason: DecisionReason
)
EOF

w $B/domain/model/ProtectionState.kt <<'EOF'
package `in`.hariom.callguard.domain.model

/** Snapshot of the settings the screening service needs for one call. */
data class ProtectionState(
    val enabled: Boolean,
    val mode: ProtectionMode,
    val pauseNotified: Boolean
)
EOF

w $B/domain/model/BlockedCall.kt <<'EOF'
package `in`.hariom.callguard.domain.model

data class BlockedCall(
    val id: Long,
    val timestampMillis: Long,
    val number: String?,
    val reason: DecisionReason,
    val mode: ProtectionMode
)
EOF

w $B/domain/model/StrictModePolicy.kt <<'EOF'
package `in`.hariom.callguard.domain.model

/** Rules about when Strict mode needs the user's attention. */
object StrictModePolicy {

    /**
     * True only when the requested change makes Strict protection newly active,
     * that is, protection ON together with Strict mode, which was not already the case.
     */
    fun becomesActive(
        wasEnabled: Boolean,
        wasMode: ProtectionMode,
        nowEnabled: Boolean,
        nowMode: ProtectionMode
    ): Boolean {
        val wasStrictActive = wasEnabled && wasMode == ProtectionMode.STRICT
        val nowStrictActive = nowEnabled && nowMode == ProtectionMode.STRICT
        return nowStrictActive && !wasStrictActive
    }

    /**
     * Strict protection is switched on and HCC CALLGUARD is the screening app, but Contacts
     * access is missing. Calls are allowed instead of blocking everyone.
     */
    fun isPausedByMissingContacts(
        enabled: Boolean,
        mode: ProtectionMode,
        readiness: ProtectionReadiness
    ): Boolean = enabled &&
        mode == ProtectionMode.STRICT &&
        readiness.role == ScreeningRoleStatus.HELD &&
        readiness.contacts != ContactsPermissionStatus.GRANTED
}
EOF

w $B/domain/repository/ContactLookupRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.NormalizedNumber

sealed interface ContactLookupResult {
    data class Saved(val displayName: String?) : ContactLookupResult
    data object NotSaved : ContactLookupResult
    data object PermissionMissing : ContactLookupResult
    data object Failed : ContactLookupResult
}

interface ContactLookupRepository {
    suspend fun lookup(number: NormalizedNumber.Valid): ContactLookupResult
}
EOF

w $B/domain/repository/NumberRuleRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.NormalizedNumber
import kotlinx.coroutines.flow.Flow

interface NumberRuleRepository {
    suspend fun isBlacklisted(number: NormalizedNumber.Valid): Boolean
    suspend fun isTrusted(number: NormalizedNumber.Valid): Boolean
    fun observeTrustedCount(): Flow<Int>
}
EOF

w $B/domain/repository/BlockedCallRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import kotlinx.coroutines.flow.Flow

interface BlockedCallRepository {
    suspend fun record(
        number: NormalizedNumber.Valid?,
        reason: DecisionReason,
        mode: ProtectionMode
    )

    fun observeTotalCount(): Flow<Int>
    fun observeCountSince(sinceMillis: Long): Flow<Int>
    fun observeRecent(limit: Int): Flow<List<BlockedCall>>
}
EOF

w $B/domain/repository/ProtectionStateRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.ProtectionState

interface ProtectionStateRepository {
    /** Reads the current settings. Fast: backed by cached local preferences. */
    suspend fun get(): ProtectionState

    suspend fun setPauseNotified(notified: Boolean)
}
EOF

w $B/domain/engine/CallDecisionEngine.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import javax.inject.Inject

/**
 * Pure decision logic. Priority:
 * 1. not an incoming call, or protection OFF  -> allow
 * 2. hidden or invalid number                 -> allow (cannot be identified safely)
 * 3. blacklisted                              -> block, even if saved in Contacts
 * 4. trusted                                  -> allow
 * 5. Smart: no rule matched                   -> allow
 *    Strict: saved contact -> allow, unsaved -> block,
 *            Contacts access missing or lookup failure -> allow (protection pauses)
 */
class CallDecisionEngine @Inject constructor(
    private val contacts: ContactLookupRepository,
    private val rules: NumberRuleRepository
) {

    suspend fun decide(
        isIncoming: Boolean,
        number: NormalizedNumber,
        enabled: Boolean,
        mode: ProtectionMode
    ): CallDecision {
        if (!isIncoming) return allow(DecisionReason.NOT_INCOMING_CALL)
        if (!enabled) return allow(DecisionReason.PROTECTION_OFF)

        val valid = when (number) {
            is NormalizedNumber.Valid -> number
            NormalizedNumber.Hidden -> return allow(DecisionReason.HIDDEN_NUMBER)
            NormalizedNumber.Invalid -> return allow(DecisionReason.INVALID_NUMBER)
        }

        if (rules.isBlacklisted(valid)) return block(DecisionReason.BLACKLISTED)
        if (rules.isTrusted(valid)) return allow(DecisionReason.TRUSTED_NUMBER)

        return when (mode) {
            ProtectionMode.SMART -> allow(DecisionReason.SMART_NO_RULE_MATCHED)
            ProtectionMode.STRICT -> decideStrict(valid)
        }
    }

    private suspend fun decideStrict(number: NormalizedNumber.Valid): CallDecision =
        when (contacts.lookup(number)) {
            is ContactLookupResult.Saved -> allow(DecisionReason.SAVED_CONTACT)
            ContactLookupResult.NotSaved -> block(DecisionReason.UNSAVED_STRICT)
            ContactLookupResult.PermissionMissing -> allow(DecisionReason.CONTACTS_PERMISSION_MISSING)
            ContactLookupResult.Failed -> allow(DecisionReason.LOOKUP_ERROR)
        }

    private fun allow(reason: DecisionReason) = CallDecision(CallAction.ALLOW, reason)

    private fun block(reason: DecisionReason) = CallDecision(CallAction.BLOCK, reason)
}
EOF

w $B/domain/engine/RecentCallGuard.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallDecision
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CompletableDeferred

/**
 * Stops one call from being processed twice. The first callback for a call decides; any
 * repeated callback for the same call reuses that decision and records nothing again.
 */
@Singleton
class RecentCallGuard(
    private val ttlMillis: Long,
    private val maxEntries: Int
) {
    @Inject
    constructor() : this(DEFAULT_TTL_MILLIS, DEFAULT_MAX_ENTRIES)

    sealed interface Claim {
        val result: CompletableDeferred<CallDecision>

        class First(override val result: CompletableDeferred<CallDecision>) : Claim
        class Duplicate(override val result: CompletableDeferred<CallDecision>) : Claim
    }

    private class Entry(
        val createdAtMillis: Long,
        val result: CompletableDeferred<CallDecision>
    )

    private val lock = Any()
    private val entries = LinkedHashMap<String, Entry>()

    fun claim(key: String, nowMillis: Long): Claim = synchronized(lock) {
        val iterator = entries.entries.iterator()
        while (iterator.hasNext()) {
            if (nowMillis - iterator.next().value.createdAtMillis > ttlMillis) iterator.remove()
        }

        val existing = entries[key]
        if (existing != null) return@synchronized Claim.Duplicate(existing.result)

        while (entries.size >= maxEntries) {
            entries.remove(entries.keys.first())
        }
        val deferred = CompletableDeferred<CallDecision>()
        entries[key] = Entry(nowMillis, deferred)
        Claim.First(deferred)
    }

    private companion object {
        const val DEFAULT_TTL_MILLIS = 15_000L
        const val DEFAULT_MAX_ENTRIES = 32
    }
}
EOF

# ================================================================ DATABASE
w $B/database/entity/TrustedNumberEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "trusted_numbers",
    indices = [Index(value = ["match_key"])]
)
data class TrustedNumberEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "normalized_number")
    val normalizedNumber: String,
    @ColumnInfo(name = "match_key")
    val matchKey: String,
    @ColumnInfo(name = "label")
    val label: String?,
    @ColumnInfo(name = "created_at")
    val createdAtMillis: Long
)
EOF

w $B/database/entity/BlockedNumberEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "blocked_numbers",
    indices = [Index(value = ["match_key"])]
)
data class BlockedNumberEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "normalized_number")
    val normalizedNumber: String,
    @ColumnInfo(name = "match_key")
    val matchKey: String,
    @ColumnInfo(name = "label")
    val label: String?,
    @ColumnInfo(name = "created_at")
    val createdAtMillis: Long
)
EOF

w $B/database/entity/BlockedCallEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "blocked_calls",
    indices = [Index(value = ["timestamp"])]
)
data class BlockedCallEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "timestamp")
    val timestampMillis: Long,
    @ColumnInfo(name = "number")
    val number: String?,
    @ColumnInfo(name = "reason")
    val reason: String,
    @ColumnInfo(name = "mode")
    val mode: String
)
EOF

w $B/database/dao/TrustedNumberDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Query
import `in`.hariom.callguard.database.entity.TrustedNumberEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface TrustedNumberDao {
    @Query("SELECT * FROM trusted_numbers WHERE match_key = :matchKey")
    suspend fun findByMatchKey(matchKey: String): List<TrustedNumberEntity>

    @Query("SELECT COUNT(*) FROM trusted_numbers")
    fun observeCount(): Flow<Int>
}
EOF

w $B/database/dao/BlockedNumberDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Query
import `in`.hariom.callguard.database.entity.BlockedNumberEntity

@Dao
interface BlockedNumberDao {
    @Query("SELECT * FROM blocked_numbers WHERE match_key = :matchKey")
    suspend fun findByMatchKey(matchKey: String): List<BlockedNumberEntity>
}
EOF

w $B/database/dao/BlockedCallDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface BlockedCallDao {
    @Insert
    suspend fun insert(entity: BlockedCallEntity)

    @Query("SELECT COUNT(*) FROM blocked_calls")
    fun observeTotal(): Flow<Int>

    @Query("SELECT COUNT(*) FROM blocked_calls WHERE timestamp >= :sinceMillis")
    fun observeSince(sinceMillis: Long): Flow<Int>

    @Query("SELECT * FROM blocked_calls ORDER BY timestamp DESC LIMIT :limit")
    fun observeRecent(limit: Int): Flow<List<BlockedCallEntity>>
}
EOF

w $B/database/CallGuardMigrations.kt <<'EOF'
package `in`.hariom.callguard.database

import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase

object CallGuardMigrations {

    /** v1 -> v2: adds trusted/blocked number tables and the blocked call log. Existing data is kept. */
    val MIGRATION_1_2: Migration = object : Migration(1, 2) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `trusted_numbers` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`normalized_number` TEXT NOT NULL, " +
                    "`match_key` TEXT NOT NULL, " +
                    "`label` TEXT, " +
                    "`created_at` INTEGER NOT NULL)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_trusted_numbers_match_key` " +
                    "ON `trusted_numbers` (`match_key`)"
            )
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `blocked_numbers` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`normalized_number` TEXT NOT NULL, " +
                    "`match_key` TEXT NOT NULL, " +
                    "`label` TEXT, " +
                    "`created_at` INTEGER NOT NULL)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_blocked_numbers_match_key` " +
                    "ON `blocked_numbers` (`match_key`)"
            )
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `blocked_calls` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`timestamp` INTEGER NOT NULL, " +
                    "`number` TEXT, " +
                    "`reason` TEXT NOT NULL, " +
                    "`mode` TEXT NOT NULL)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_blocked_calls_timestamp` " +
                    "ON `blocked_calls` (`timestamp`)"
            )
        }
    }
}
EOF

# ================================================================ DATA
w $B/data/contacts/ContactLookupRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.contacts

import android.content.Context
import android.net.Uri
import android.provider.ContactsContract
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.permissions.PermissionChecker
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Uses Android's own phone lookup, which understands formatting and country prefixes.
 * Several contacts with the same number, or several numbers on one contact, are fine:
 * any match means the caller is saved. Nothing is cached or uploaded.
 */
@Singleton
class ContactLookupRepositoryImpl @Inject constructor(
    @ApplicationContext private val context: Context,
    private val permissions: PermissionChecker
) : ContactLookupRepository {

    override suspend fun lookup(number: NormalizedNumber.Valid): ContactLookupResult =
        withContext(Dispatchers.IO) {
            if (!permissions.isContactsGranted()) return@withContext ContactLookupResult.PermissionMissing
            try {
                val uri = Uri.withAppendedPath(
                    ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
                    Uri.encode(number.canonical)
                )
                val cursor = context.contentResolver.query(
                    uri,
                    arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME),
                    null,
                    null,
                    null
                ) ?: return@withContext ContactLookupResult.Failed

                cursor.use {
                    if (it.moveToFirst()) {
                        ContactLookupResult.Saved(it.getString(0))
                    } else {
                        ContactLookupResult.NotSaved
                    }
                }
            } catch (error: CancellationException) {
                throw error
            } catch (error: SecurityException) {
                ContactLookupResult.PermissionMissing
            } catch (error: Exception) {
                ContactLookupResult.Failed
            }
        }
}
EOF

w $B/data/rules/NumberRuleRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow

@Singleton
class NumberRuleRepositoryImpl @Inject constructor(
    private val trustedDao: TrustedNumberDao,
    private val blockedDao: BlockedNumberDao
) : NumberRuleRepository {

    // The database narrows candidates by a short key; the exact comparison is done here.
    override suspend fun isBlacklisted(number: NormalizedNumber.Valid): Boolean =
        blockedDao.findByMatchKey(number.matchKey).any { matches(it.normalizedNumber, number) }

    override suspend fun isTrusted(number: NormalizedNumber.Valid): Boolean =
        trustedDao.findByMatchKey(number.matchKey).any { matches(it.normalizedNumber, number) }

    override fun observeTrustedCount(): Flow<Int> = trustedDao.observeCount()

    private fun matches(stored: String, incoming: NormalizedNumber.Valid): Boolean {
        val storedNumber = PhoneNumberNormalizer.normalize(stored) as? NormalizedNumber.Valid
            ?: return false
        return PhoneNumberNormalizer.areSameNumber(storedNumber, incoming)
    }
}
EOF

w $B/data/blocked/BlockedCallRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.blocked

import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class BlockedCallRepositoryImpl @Inject constructor(
    private val dao: BlockedCallDao
) : BlockedCallRepository {

    /** Only calls that HCC CALLGUARD itself blocked are stored. Allowed calls are never recorded. */
    override suspend fun record(
        number: NormalizedNumber.Valid?,
        reason: DecisionReason,
        mode: ProtectionMode
    ) {
        dao.insert(
            BlockedCallEntity(
                timestampMillis = System.currentTimeMillis(),
                number = number?.canonical,
                reason = reason.name,
                mode = mode.name
            )
        )
    }

    override fun observeTotalCount(): Flow<Int> = dao.observeTotal()

    override fun observeCountSince(sinceMillis: Long): Flow<Int> = dao.observeSince(sinceMillis)

    override fun observeRecent(limit: Int): Flow<List<BlockedCall>> =
        dao.observeRecent(limit).map { rows ->
            rows.map { row ->
                BlockedCall(
                    id = row.id,
                    timestampMillis = row.timestampMillis,
                    number = row.number,
                    reason = DecisionReason.fromName(row.reason),
                    mode = ProtectionMode.fromName(row.mode)
                )
            }
        }
}
EOF

w $B/data/settings/ProtectionStateRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.settings

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import `in`.hariom.callguard.domain.model.ProtectionState
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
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
    private val dataStore: DataStore<Preferences>
) : ProtectionStateRepository {

    override suspend fun get(): ProtectionState = ProtectionState(
        enabled = settings.protectionEnabled.first(),
        mode = settings.protectionMode.first(),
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
EOF

# ================================================================ SERVICE
w $B/service/ProtectionNotifier.kt <<'EOF'
package `in`.hariom.callguard.service

import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.MainActivity
import `in`.hariom.callguard.R
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class ProtectionNotifier @Inject constructor(
    @ApplicationContext private val context: Context
) {

    /** Posts a notification only if the user has allowed notifications. Never throws. */
    @SuppressLint("MissingPermission")
    fun notifyProtectionPaused() {
        try {
            val manager = NotificationManagerCompat.from(context)
            if (!manager.areNotificationsEnabled()) return

            context.getSystemService(NotificationManager::class.java)?.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Protection status",
                    NotificationManager.IMPORTANCE_DEFAULT
                )
            )

            val openApp = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_shield)
                .setContentTitle("Strict protection is paused")
                .setContentText("Contacts access is off, so calls are being allowed.")
                .setContentIntent(openApp)
                .setAutoCancel(true)
                .build()
            manager.notify(NOTIFICATION_ID, notification)
        } catch (error: SecurityException) {
            // Notifications not permitted; the in-app notice still shows the problem.
        }
    }

    private companion object {
        const val CHANNEL_ID = "protection_status"
        const val NOTIFICATION_ID = 1001
    }
}
EOF

w app/src/main/res/drawable/ic_stat_shield.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFFFFF"
        android:pathData="M12,2 L4,5 L4,11 C4,16 7.4,20.7 12,22 C16.6,20.7 20,16 20,11 L20,5 Z" />
</vector>
EOF

w $B/service/HccCallScreeningService.kt <<'EOF'
package `in`.hariom.callguard.service

import android.telecom.Call
import android.telecom.CallScreeningService
import android.telecom.TelecomManager
import dagger.hilt.android.AndroidEntryPoint
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
import `in`.hariom.callguard.domain.engine.RecentCallGuard
import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionState
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
import javax.inject.Inject
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Screens incoming calls locally. No network access. Work happens off the main thread, and
 * if anything is slow or fails the call is allowed (fail open) so a caller is never blocked
 * by a bug.
 */
@AndroidEntryPoint
class HccCallScreeningService : CallScreeningService() {

    @Inject lateinit var engine: CallDecisionEngine
    @Inject lateinit var protectionStateRepository: ProtectionStateRepository
    @Inject lateinit var blockedCalls: BlockedCallRepository
    @Inject lateinit var recentCalls: RecentCallGuard
    @Inject lateinit var notifier: ProtectionNotifier

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    override fun onScreenCall(callDetails: Call.Details) {
        scope.launch { screen(callDetails) }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private suspend fun screen(details: Call.Details) {
        val key = "${details.creationTimeMillis}|${details.handle?.schemeSpecificPart.orEmpty()}"
        when (val claim = recentCalls.claim(key, System.currentTimeMillis())) {
            is RecentCallGuard.Claim.Duplicate -> respond(details, claim.result.await())
            is RecentCallGuard.Claim.First -> screenFirst(details, claim)
        }
    }

    private suspend fun screenFirst(details: Call.Details, claim: RecentCallGuard.Claim.First) {
        val number = extractNumber(details)
        var state: ProtectionState? = null
        var decision = CallDecision(CallAction.ALLOW, DecisionReason.INTERNAL_ERROR)
        try {
            decision = withTimeoutOrNull(DECISION_TIMEOUT_MILLIS) {
                val current = protectionStateRepository.get()
                state = current
                engine.decide(
                    isIncoming = details.callDirection == Call.Details.DIRECTION_INCOMING,
                    number = number,
                    enabled = current.enabled,
                    mode = current.mode
                )
            } ?: CallDecision(CallAction.ALLOW, DecisionReason.SCREENING_TIMEOUT)
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            decision = CallDecision(CallAction.ALLOW, DecisionReason.INTERNAL_ERROR)
        } finally {
            claim.result.complete(decision)
        }

        respond(details, decision)
        afterResponse(decision, number, state)
    }

    private fun extractNumber(details: Call.Details): NormalizedNumber {
        if (details.handlePresentation != TelecomManager.PRESENTATION_ALLOWED) {
            return NormalizedNumber.Hidden
        }
        return PhoneNumberNormalizer.normalize(details.handle?.schemeSpecificPart)
    }

    private fun respond(details: Call.Details, decision: CallDecision) {
        val response = if (decision.action == CallAction.BLOCK) {
            // Disallow + reject: the call does not ring. No missed-call notification is shown.
            // The system call log is left to Android's default behaviour.
            CallResponse.Builder()
                .setDisallowCall(true)
                .setRejectCall(true)
                .setSkipNotification(true)
                .build()
        } else {
            CallResponse.Builder().build()
        }
        respondToCall(details, response)
    }

    /** Bookkeeping runs after the answer is sent, and can never change it. */
    private suspend fun afterResponse(
        decision: CallDecision,
        number: NormalizedNumber,
        state: ProtectionState?
    ) {
        try {
            if (decision.action == CallAction.BLOCK) {
                blockedCalls.record(
                    number = number as? NormalizedNumber.Valid,
                    reason = decision.reason,
                    mode = state?.mode ?: ProtectionMode.SMART
                )
            }
            when (decision.reason) {
                DecisionReason.CONTACTS_PERMISSION_MISSING -> {
                    if (state != null && !state.pauseNotified) {
                        notifier.notifyProtectionPaused()
                        protectionStateRepository.setPauseNotified(true)
                    }
                }

                DecisionReason.SAVED_CONTACT, DecisionReason.UNSAVED_STRICT -> {
                    if (state?.pauseNotified == true) {
                        protectionStateRepository.setPauseNotified(false)
                    }
                }

                else -> Unit
            }
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            // Ignore: logging a call must never affect screening.
        }
    }

    private companion object {
        /** Android's screening deadline is about 5 seconds; stay well inside it. */
        const val DECISION_TIMEOUT_MILLIS = 3_000L
    }
}
EOF

# ================================================================ UI
w $B/ui/components/ProtectionPausedCard.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import `in`.hariom.callguard.ui.theme.StatusAmber

/** Shown when Strict protection is ON but Contacts access is missing, so calls are allowed. */
@Composable
fun ProtectionPausedCard(onOpenSetup: () -> Unit, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    var notificationsAllowed by remember { mutableStateOf(notificationsGranted(context)) }
    val launcher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted -> notificationsAllowed = granted }

    PremiumCard(
        modifier = modifier,
        containerColor = StatusAmber.copy(alpha = 0.15f),
        borderColor = StatusAmber.copy(alpha = 0.6f)
    ) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Strict protection is paused", style = MaterialTheme.typography.titleMedium)
            Text(
                text = "Contacts access is off, so HCC CALLGUARD cannot tell saved contacts from " +
                    "unknown callers. To avoid blocking everyone, it is allowing calls until " +
                    "access is restored.",
                style = MaterialTheme.typography.bodyMedium
            )
            Button(onClick = onOpenSetup) { Text("Fix in setup") }
            if (!notificationsAllowed && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                OutlinedButton(
                    onClick = { launcher.launch(Manifest.permission.POST_NOTIFICATIONS) }
                ) { Text("Allow notifications") }
            }
        }
    }
}

private fun notificationsGranted(context: Context): Boolean =
    Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
        ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
        PackageManager.PERMISSION_GRANTED
EOF

w $B/ui/components/BlockedCallRow.kt <<'EOF'
package `in`.hariom.callguard.ui.components

import android.text.format.DateUtils
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Block
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.ui.theme.StatusRed

val DecisionReason.displayText: String
    get() = when (this) {
        DecisionReason.BLACKLISTED -> "On your blacklist"
        DecisionReason.UNSAVED_STRICT -> "Not in your contacts (Strict mode)"
        DecisionReason.PROTECTION_OFF -> "Protection was off"
        DecisionReason.NOT_INCOMING_CALL -> "Not an incoming call"
        DecisionReason.HIDDEN_NUMBER -> "Hidden number"
        DecisionReason.INVALID_NUMBER -> "Invalid number"
        DecisionReason.TRUSTED_NUMBER -> "Trusted number"
        DecisionReason.SAVED_CONTACT -> "Saved contact"
        DecisionReason.SMART_NO_RULE_MATCHED -> "No rule matched (Smart mode)"
        DecisionReason.CONTACTS_PERMISSION_MISSING -> "Contacts access missing"
        DecisionReason.LOOKUP_ERROR -> "Contact lookup failed"
        DecisionReason.SCREENING_TIMEOUT -> "Screening took too long"
        DecisionReason.INTERNAL_ERROR -> "Unknown reason"
    }

@Composable
fun BlockedCallRow(call: BlockedCall, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val time = remember(call.timestampMillis) {
        DateUtils.formatDateTime(
            context,
            call.timestampMillis,
            DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_ABBREV_MONTH
        )
    }
    Row(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Icon(imageVector = Icons.Filled.Block, contentDescription = null, tint = StatusRed)
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = call.number ?: "Hidden number",
                style = MaterialTheme.typography.titleMedium
            )
            Text(
                text = call.reason.displayText,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        Text(
            text = time,
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}
EOF

w $B/features/dashboard/DashboardViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.dashboard

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import java.time.LocalDate
import java.time.ZoneId
import javax.inject.Inject
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.stateIn

data class DashboardStats(
    val blockedToday: Int = 0,
    val totalBlocked: Int = 0,
    val trusted: Int = 0
)

@OptIn(ExperimentalCoroutinesApi::class)
@HiltViewModel
class DashboardViewModel @Inject constructor(
    blockedCalls: BlockedCallRepository,
    rules: NumberRuleRepository
) : ViewModel() {

    /** Re-evaluated every minute so "today" rolls over at midnight. */
    private val startOfToday = flow {
        while (true) {
            emit(LocalDate.now().atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli())
            delay(60_000)
        }
    }.distinctUntilChanged()

    val stats: StateFlow<DashboardStats> = combine(
        startOfToday.flatMapLatest { blockedCalls.observeCountSince(it) },
        blockedCalls.observeTotalCount(),
        rules.observeTrustedCount()
    ) { today, total, trusted ->
        DashboardStats(blockedToday = today, totalBlocked = total, trusted = trusted)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), DashboardStats())

    val recent: StateFlow<List<BlockedCall>> = blockedCalls.observeRecent(3)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())
}
EOF

w $B/features/history/HistoryViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.history

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn

@HiltViewModel
class HistoryViewModel @Inject constructor(
    blockedCalls: BlockedCallRepository
) : ViewModel() {

    val calls: StateFlow<List<BlockedCall>> = blockedCalls.observeRecent(100)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())
}
EOF

w $B/features/history/HistoryScreen.kt <<'EOF'
package `in`.hariom.callguard.features.history

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.History
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.ui.components.BlockedCallRow
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold

@Composable
fun HistoryScreen(viewModel: HistoryViewModel = hiltViewModel()) {
    val calls by viewModel.calls.collectAsStateWithLifecycle()

    if (calls.isEmpty()) {
        FeatureEmptyScreen(
            title = "Blocked History",
            icon = Icons.Filled.History,
            emptyTitle = "No blocked calls yet",
            emptyDescription = "Calls blocked by HCC CALLGUARD will be listed here with the " +
                "date and reason. History is kept only on this device."
        )
    } else {
        ScreenScaffold(title = "Blocked History") { padding ->
            LazyColumn(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(padding),
                contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                items(calls, key = { it.id }) { call ->
                    PremiumCard { BlockedCallRow(call = call) }
                }
            }
        }
    }
}
EOF

# ================================================================ TESTS
w $T/domain/number/PhoneNumberNormalizerTest.kt <<'EOF'
package `in`.hariom.callguard.domain.number

import `in`.hariom.callguard.domain.model.NormalizedNumber
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PhoneNumberNormalizerTest {

    private fun valid(raw: String): NormalizedNumber.Valid =
        PhoneNumberNormalizer.normalize(raw) as NormalizedNumber.Valid

    @Test
    fun formattedInternationalNumber_isCleaned() {
        val number = valid("+91 98765-43210")
        assertEquals("919876543210", number.digits)
        assertTrue(number.hasPlus)
        assertEquals("+919876543210", number.canonical)
    }

    @Test
    fun nationalNumber_keepsNoPlus() {
        val number = valid("(987) 654 3210")
        assertEquals("9876543210", number.digits)
        assertFalse(number.hasPlus)
    }

    @Test
    fun doubleZeroPrefix_becomesInternational() {
        val number = valid("0091 9876543210")
        assertEquals("919876543210", number.digits)
        assertTrue(number.hasPlus)
    }

    @Test
    fun missingValues_areHidden() {
        assertEquals(NormalizedNumber.Hidden, PhoneNumberNormalizer.normalize(null))
        assertEquals(NormalizedNumber.Hidden, PhoneNumberNormalizer.normalize(""))
        assertEquals(NormalizedNumber.Hidden, PhoneNumberNormalizer.normalize("   "))
    }

    @Test
    fun nonNumbers_areInvalid() {
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("abc123"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("12"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("1234567890123456"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("+91+98765"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("*67123456"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("00"))
    }

    @Test
    fun internationalNumbers_mustMatchExactly() {
        assertTrue(PhoneNumberNormalizer.areSameNumber(valid("+919876543210"), valid("0091 98765 43210")))
        assertFalse(PhoneNumberNormalizer.areSameNumber(valid("+919876543210"), valid("+449876543210")))
    }

    @Test
    fun nationalNumber_matchesInternationalSuffix() {
        assertTrue(PhoneNumberNormalizer.areSameNumber(valid("9876543210"), valid("+919876543210")))
        assertTrue(PhoneNumberNormalizer.areSameNumber(valid("09876543210"), valid("+919876543210")))
    }

    @Test
    fun shortNationalNumber_doesNotMatchLongInternational() {
        assertFalse(PhoneNumberNormalizer.areSameNumber(valid("543210"), valid("+919876543210")))
    }

    @Test
    fun twoNationalNumbers_matchOnlyWhenEqual() {
        assertTrue(PhoneNumberNormalizer.areSameNumber(valid("09876543210"), valid("9876543210")))
        assertFalse(PhoneNumberNormalizer.areSameNumber(valid("919876543210"), valid("9876543210")))
    }

    @Test
    fun matchKey_isLastSevenDigits() {
        assertEquals("6543210", valid("+919876543210").matchKey)
        assertEquals("6543210", valid("9876543210").matchKey)
        assertEquals("112", valid("112").matchKey)
    }
}
EOF

w $T/domain/engine/CallDecisionEngineTest.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Test

class CallDecisionEngineTest {

    private class FakeContacts(var result: ContactLookupResult) : ContactLookupRepository {
        var lookups = 0
        override suspend fun lookup(number: NormalizedNumber.Valid): ContactLookupResult {
            lookups++
            return result
        }
    }

    private class FakeRules(
        private val blocked: Set<String> = emptySet(),
        private val trusted: Set<String> = emptySet()
    ) : NumberRuleRepository {
        override suspend fun isBlacklisted(number: NormalizedNumber.Valid) = number.canonical in blocked
        override suspend fun isTrusted(number: NormalizedNumber.Valid) = number.canonical in trusted
        override fun observeTrustedCount(): Flow<Int> = flowOf(trusted.size)
    }

    private val caller = "+919876543210"

    private fun number(raw: String): NormalizedNumber = PhoneNumberNormalizer.normalize(raw)

    private fun decide(
        contacts: FakeContacts,
        rules: FakeRules = FakeRules(),
        number: NormalizedNumber = number(caller),
        enabled: Boolean = true,
        mode: ProtectionMode = ProtectionMode.STRICT,
        incoming: Boolean = true
    ) = runBlocking {
        CallDecisionEngine(contacts, rules).decide(incoming, number, enabled, mode)
    }

    @Test
    fun strict_savedNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.Saved("Asha")))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.SAVED_CONTACT, result.reason)
    }

    @Test
    fun strict_unsavedNumber_isBlocked() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved))
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.UNSAVED_STRICT, result.reason)
    }

    @Test
    fun strict_whitelistedNumber_isAllowedWithoutContactLookup() {
        val contacts = FakeContacts(ContactLookupResult.NotSaved)
        val result = decide(contacts, FakeRules(trusted = setOf("+919876543210")))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.TRUSTED_NUMBER, result.reason)
        assertEquals(0, contacts.lookups)
    }

    @Test
    fun blacklistedSavedNumber_isBlocked() {
        val contacts = FakeContacts(ContactLookupResult.Saved("Asha"))
        val result = decide(contacts, FakeRules(blocked = setOf("+919876543210")))
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
    }

    @Test
    fun privateNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), number = NormalizedNumber.Hidden)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.HIDDEN_NUMBER, result.reason)
    }

    @Test
    fun protectionOff_allowsEvenBlacklistedNumbers() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf("+919876543210")),
            enabled = false
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.PROTECTION_OFF, result.reason)
    }

    @Test
    fun strict_missingContactsPermission_pausesInsteadOfBlocking() {
        val result = decide(FakeContacts(ContactLookupResult.PermissionMissing))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.CONTACTS_PERMISSION_MISSING, result.reason)
    }

    @Test
    fun invalidNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), number = NormalizedNumber.Invalid)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.INVALID_NUMBER, result.reason)
    }

    @Test
    fun strict_lookupFailure_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.Failed))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.LOOKUP_ERROR, result.reason)
    }

    @Test
    fun blacklist_beatsTrusted() {
        val rules = FakeRules(blocked = setOf("+919876543210"), trusted = setOf("+919876543210"))
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), rules)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
    }

    @Test
    fun smart_noRule_isAllowed_andNeverReadsContacts() {
        val contacts = FakeContacts(ContactLookupResult.NotSaved)
        val result = decide(contacts, mode = ProtectionMode.SMART)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.SMART_NO_RULE_MATCHED, result.reason)
        assertEquals(0, contacts.lookups)
    }

    @Test
    fun smart_blacklistedNumber_isBlocked() {
        val result = decide(
            FakeContacts(ContactLookupResult.Saved("Asha")),
            FakeRules(blocked = setOf("+919876543210")),
            mode = ProtectionMode.SMART
        )
        assertEquals(CallAction.BLOCK, result.action)
    }

    @Test
    fun outgoingCall_isNeverBlocked() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf("+919876543210")),
            incoming = false
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.NOT_INCOMING_CALL, result.reason)
    }
}
EOF

w $T/domain/engine/RecentCallGuardTest.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.DecisionReason
import org.junit.Assert.assertTrue
import org.junit.Test

class RecentCallGuardTest {

    @Test
    fun secondClaimForSameCall_isDuplicate() {
        val guard = RecentCallGuard(ttlMillis = 5_000, maxEntries = 8)
        val first = guard.claim("call-1", 0)
        val second = guard.claim("call-1", 1_000)
        assertTrue(first is RecentCallGuard.Claim.First)
        assertTrue(second is RecentCallGuard.Claim.Duplicate)
    }

    @Test
    fun duplicateSharesTheFirstDecision() {
        val guard = RecentCallGuard(ttlMillis = 5_000, maxEntries = 8)
        val first = guard.claim("call-1", 0)
        val second = guard.claim("call-1", 10)
        val decision = CallDecision(CallAction.BLOCK, DecisionReason.UNSAVED_STRICT)
        first.result.complete(decision)
        assertTrue(second.result.isCompleted)
        assertTrue(second.result.getCompleted() == decision)
    }

    @Test
    fun differentCalls_areIndependent() {
        val guard = RecentCallGuard(ttlMillis = 5_000, maxEntries = 8)
        assertTrue(guard.claim("call-1", 0) is RecentCallGuard.Claim.First)
        assertTrue(guard.claim("call-2", 0) is RecentCallGuard.Claim.First)
    }

    @Test
    fun expiredEntry_canBeClaimedAgain() {
        val guard = RecentCallGuard(ttlMillis = 5_000, maxEntries = 8)
        guard.claim("call-1", 0)
        assertTrue(guard.claim("call-1", 6_000) is RecentCallGuard.Claim.First)
    }

    @Test
    fun oldestEntryIsDropped_whenFull() {
        val guard = RecentCallGuard(ttlMillis = 60_000, maxEntries = 2)
        guard.claim("a", 0)
        guard.claim("b", 1)
        guard.claim("c", 2)
        assertTrue(guard.claim("a", 3) is RecentCallGuard.Claim.First)
    }
}
EOF

w $T/domain/model/StrictPausePolicyTest.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StrictPausePolicyTest {

    private fun readiness(contacts: ContactsPermissionStatus, role: ScreeningRoleStatus) =
        ProtectionReadiness(contacts, role)

    @Test
    fun strictOn_roleHeld_contactsMissing_isPaused() {
        assertTrue(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = true,
                mode = ProtectionMode.STRICT,
                readiness = readiness(ContactsPermissionStatus.PERMANENTLY_DENIED, ScreeningRoleStatus.HELD)
            )
        )
    }

    @Test
    fun contactsGranted_isNotPaused() {
        assertFalse(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = true,
                mode = ProtectionMode.STRICT,
                readiness = readiness(ContactsPermissionStatus.GRANTED, ScreeningRoleStatus.HELD)
            )
        )
    }

    @Test
    fun smartMode_isNeverPausedByContacts() {
        assertFalse(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = true,
                mode = ProtectionMode.SMART,
                readiness = readiness(ContactsPermissionStatus.DENIED, ScreeningRoleStatus.HELD)
            )
        )
    }

    @Test
    fun protectionOff_orRoleMissing_isNotPaused() {
        assertFalse(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = false,
                mode = ProtectionMode.STRICT,
                readiness = readiness(ContactsPermissionStatus.DENIED, ScreeningRoleStatus.HELD)
            )
        )
        assertFalse(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = true,
                mode = ProtectionMode.STRICT,
                readiness = readiness(ContactsPermissionStatus.DENIED, ScreeningRoleStatus.NOT_HELD)
            )
        )
    }
}
EOF

echo
echo "Phase 3 files created. Next: commit, push and watch the build."
