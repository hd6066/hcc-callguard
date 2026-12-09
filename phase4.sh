#!/usr/bin/env bash
# HCC CALLGUARD - Phase 4 generator (Smart Mode & Protection Rules).
# Run from the repo root (~/hcc-callguard) after the updater build has passed.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/features/update" ]; then
  echo "ERROR: Updater files not found. Run this inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/features/lists" ]; then
  echo "ERROR: Phase 4 already applied. Not overwriting."; exit 1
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
sed -i 's/?.toIntOrNull() ?: 5$/?.toIntOrNull() ?: 6/; s/?: "0.5.0"$/?: "0.6.0"/' app/build.gradle.kts

# ---- Room: schema v3
rep $B/database/CallGuardDatabase.kt <<'EOF'
import `in`.hariom.callguard.database.entity.BlockedCallEntity
@@@@
import `in`.hariom.callguard.database.dao.ProfileDao
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import `in`.hariom.callguard.database.entity.ProtectionProfileEntity
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
        BlockedCallEntity::class
    ],
    version = 2,
@@@@
        BlockedCallEntity::class,
        ProtectionProfileEntity::class
    ],
    version = 3,
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
    abstract fun blockedCallDao(): BlockedCallDao
@@@@
    abstract fun blockedCallDao(): BlockedCallDao
    abstract fun profileDao(): ProfileDao
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
import `in`.hariom.callguard.database.dao.BlockedCallDao
@@@@
import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.dao.ProfileDao
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
            .addMigrations(CallGuardMigrations.MIGRATION_1_2)
@@@@
            .addMigrations(CallGuardMigrations.MIGRATION_1_2, CallGuardMigrations.MIGRATION_2_3)
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
    fun provideBlockedCallDao(database: CallGuardDatabase): BlockedCallDao =
        database.blockedCallDao()
@@@@
    fun provideBlockedCallDao(database: CallGuardDatabase): BlockedCallDao =
        database.blockedCallDao()

    @Provides
    fun provideProfileDao(database: CallGuardDatabase): ProfileDao = database.profileDao()
EOF

# ---- DI bindings
rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.UpdateRepository
@@@@
import `in`.hariom.callguard.data.profiles.ProfileRepositoryImpl
import `in`.hariom.callguard.data.rules.BlockedNumbersRepositoryImpl
import `in`.hariom.callguard.data.rules.TrustedNumbersRepositoryImpl
import `in`.hariom.callguard.data.settings.SmartRulesRepositoryImpl
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import `in`.hariom.callguard.domain.repository.ProfileRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import `in`.hariom.callguard.domain.repository.UpdateRepository
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    abstract fun bindUpdateRepository(impl: UpdateRepositoryImpl): UpdateRepository
@@@@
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
EOF

# ---- Protection state now carries the Smart rules
rep $B/data/settings/ProtectionStateRepositoryImpl.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
@@@@
import `in`.hariom.callguard.domain.repository.ProtectionStateRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
EOF

rep $B/data/settings/ProtectionStateRepositoryImpl.kt <<'EOF'
    private val settings: SettingsRepository,
    private val dataStore: DataStore<Preferences>
) : ProtectionStateRepository {
@@@@
    private val settings: SettingsRepository,
    private val smartRules: SmartRulesRepository,
    private val dataStore: DataStore<Preferences>
) : ProtectionStateRepository {
EOF

rep $B/data/settings/ProtectionStateRepositoryImpl.kt <<'EOF'
        mode = settings.protectionMode.first(),
@@@@
        mode = settings.protectionMode.first(),
        rules = smartRules.get(),
EOF

# ---- Service passes the rules and records the rule that decided
rep $B/service/HccCallScreeningService.kt <<'EOF'
                    mode = current.mode
                )
@@@@
                    mode = current.mode,
                    rules = current.rules
                )
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
                    mode = state?.mode ?: ProtectionMode.SMART
                )
@@@@
                    mode = state?.mode ?: ProtectionMode.SMART,
                    ruleLabel = decision.ruleLabel
                )
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
DecisionReason.SAVED_CONTACT, DecisionReason.UNSAVED_STRICT -> {
@@@@
DecisionReason.SAVED_CONTACT,
                DecisionReason.UNSAVED_STRICT,
                DecisionReason.UNKNOWN_CALLER_SMART -> {
EOF

rep $B/service/ProtectionNotifier.kt <<'EOF'
.setContentTitle("Strict protection is paused")
@@@@
.setContentTitle("Call blocking is paused")
EOF

# ---- UI text that changed meaning
rep $B/ui/components/BlockedCallRow.kt <<'EOF'
        DecisionReason.UNSAVED_STRICT -> "Not in your contacts (Strict mode)"
@@@@
        DecisionReason.UNSAVED_STRICT -> "Not in your contacts (Strict mode)"
        DecisionReason.EMERGENCY_NUMBER -> "Emergency number"
        DecisionReason.UNKNOWN_CALLER_SMART -> "Not in your contacts (Smart rule)"
EOF

rep $B/ui/components/BlockedCallRow.kt <<'EOF'
text = call.reason.displayText,
@@@@
text = call.ruleLabel?.let { "${call.reason.displayText} ($it)" } ?: call.reason.displayText,
EOF

rep $B/ui/components/ReadinessCard.kt <<'EOF'
"Strict mode needs it."
@@@@
"Strict mode and the unknown-caller rule need it."
EOF

rep $B/ui/components/Sections.kt <<'EOF'
"call screening app. Strict mode uses your saved contacts. Smart mode blocks " +
@@@@
"call screening app. Strict mode uses your saved contacts, whitelist and " +
EOF

rep $B/ui/components/Sections.kt <<'EOF'
"nothing until whitelist and blacklist management arrives.",
@@@@
"blacklist. Smart mode follows the rules you set on the Protection screen.",
EOF

rep $B/features/protection/ProtectionScreen.kt <<'EOF'
            SectionHeader("Rules")
@@@@
            SmartRulesSection()

            ProfilesSection(onApplyMode = viewModel::setMode)

            SectionHeader("Rules")
EOF

rep README.md <<'EOF'
Hidden or invalid numbers are always allowed for now. Smart mode has no rules to apply
until whitelist and blacklist management is built (Phase 4); the trusted and blocked number
tables exist but are empty. Firewall, automation, analytics and backup screens show empty
states until their phases are built.
@@@@
**Phase 4: protection rules.** Whitelist and blacklist management (add manually or from
Contacts, edit, delete, search, sort, duplicate detection), emergency numbers that are
always allowed, Smart mode rule toggles and list priority, and saved protection profiles.
Hidden or invalid numbers are always allowed for now (firewall rules arrive in Phase 5).
Automation, analytics and backup screens show empty states until their phases are built.
EOF

rep CHANGELOG.md <<'EOF'
## [0.5.0] - In-app updates
@@@@
## [0.6.0] - Phase 4

### Added
- Whitelist and blacklist screens: add manually, pick from Contacts (no extra permission),
  edit, delete, search, sort and duplicate detection.
- Add a blocked caller to the whitelist or blacklist straight from Blocked History.
- Emergency numbers: whitelist entries that are allowed even when blacklisted.
- Smart mode rules with individual toggles (blacklist, whitelist, block callers not in
  contacts) and a choice of which list wins when a number is on both.
- Protection profiles: save the current mode and rules under a name, apply or delete later.
- Blocked calls now record which rule caused the decision.
- Room schema v3 (profiles table, emergency flag, rule label) with a real migration.
- Unit tests for the engine priorities and the list search and sort.

### Notes
- Strict mode always applies emergency numbers, the blacklist, the whitelist and Contacts.
- Hidden numbers are still always allowed; firewall rules come in Phase 5.

## [0.5.0] - In-app updates
EOF

# ================================================================ DOMAIN
w $B/domain/model/SmartRules.kt <<'EOF'
package `in`.hariom.callguard.domain.model

enum class ListPriority {
    /** A number on both lists is blocked. */
    BLACKLIST_FIRST,

    /** A number on both lists is allowed. */
    WHITELIST_FIRST;

    companion object {
        fun fromName(name: String?): ListPriority =
            entries.firstOrNull { it.name == name } ?: BLACKLIST_FIRST
    }
}

/** Settings for Smart mode. Strict mode ignores these. */
data class SmartRules(
    val blacklistEnabled: Boolean = true,
    val whitelistEnabled: Boolean = true,
    val blockUnknownCallers: Boolean = false,
    val listPriority: ListPriority = ListPriority.BLACKLIST_FIRST
)
EOF

w $B/domain/model/NumberEntry.kt <<'EOF'
package `in`.hariom.callguard.domain.model

/** One row of the whitelist or blacklist. [number] is the canonical form. */
data class NumberEntry(
    val id: Long,
    val number: String,
    val label: String,
    val isEmergency: Boolean,
    val createdAtMillis: Long
) {
    val title: String
        get() = label.ifBlank { number }
}

/** What the engine needs to know about a matching list entry. */
data class NumberMatch(
    val id: Long,
    val label: String,
    val isEmergency: Boolean
)

enum class ListSort {
    NEWEST,
    OLDEST,
    NAME,
    NUMBER
}

sealed interface SaveResult {
    data class Saved(val id: Long) : SaveResult
    data class Duplicate(val existing: NumberEntry) : SaveResult
    data object InvalidNumber : SaveResult
    data object NotFound : SaveResult
}
EOF

w $B/domain/model/ProtectionProfile.kt <<'EOF'
package `in`.hariom.callguard.domain.model

data class ProtectionProfile(
    val id: Long,
    val name: String,
    val mode: ProtectionMode,
    val rules: SmartRules,
    val createdAtMillis: Long
)

sealed interface ProfileSaveResult {
    data class Saved(val id: Long) : ProfileSaveResult
    data object BlankName : ProfileSaveResult
    data object DuplicateName : ProfileSaveResult
}
EOF

w $B/domain/model/ProtectionState.kt <<'EOF'
package `in`.hariom.callguard.domain.model

/** Snapshot of the settings the screening service needs for one call. */
data class ProtectionState(
    val enabled: Boolean,
    val mode: ProtectionMode,
    val rules: SmartRules,
    val pauseNotified: Boolean
)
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
    EMERGENCY_NUMBER,
    BLACKLISTED,
    TRUSTED_NUMBER,
    SAVED_CONTACT,
    UNSAVED_STRICT,
    UNKNOWN_CALLER_SMART,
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

/** [ruleLabel] names the list entry that caused the decision, when there is one. */
data class CallDecision(
    val action: CallAction,
    val reason: DecisionReason,
    val ruleLabel: String? = null
)
EOF

w $B/domain/model/BlockedCall.kt <<'EOF'
package `in`.hariom.callguard.domain.model

data class BlockedCall(
    val id: Long,
    val timestampMillis: Long,
    val number: String?,
    val reason: DecisionReason,
    val mode: ProtectionMode,
    val ruleLabel: String? = null
)
EOF

w $B/domain/number/NumberListFilter.kt <<'EOF'
package `in`.hariom.callguard.domain.number

import `in`.hariom.callguard.domain.model.ListSort
import `in`.hariom.callguard.domain.model.NumberEntry

object NumberListFilter {

    /** Searches names and numbers (digits only, so "98765 43" finds "+919876543210"). */
    fun apply(entries: List<NumberEntry>, query: String, sort: ListSort): List<NumberEntry> {
        val text = query.trim()
        val digits = text.filter { it in '0'..'9' }
        val filtered = if (text.isEmpty()) {
            entries
        } else {
            entries.filter { entry ->
                entry.label.contains(text, ignoreCase = true) ||
                    entry.number.contains(text) ||
                    (digits.isNotEmpty() && entry.number.filter { it in '0'..'9' }.contains(digits))
            }
        }
        return when (sort) {
            ListSort.NEWEST -> filtered.sortedByDescending { it.createdAtMillis }
            ListSort.OLDEST -> filtered.sortedBy { it.createdAtMillis }
            ListSort.NAME -> filtered.sortedWith(
                compareBy<NumberEntry> { it.label.isBlank() }.thenBy { it.label.lowercase() }
            )
            ListSort.NUMBER -> filtered.sortedBy { it.number }
        }
    }
}
EOF

w $B/domain/repository/NumberRuleRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
import kotlinx.coroutines.flow.Flow

interface NumberRuleRepository {
    suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch?

    /** When a number is listed more than once, an emergency entry is preferred. */
    suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch?

    fun observeTrustedCount(): Flow<Int>
}
EOF

w $B/domain/repository/NumberListRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import kotlinx.coroutines.flow.Flow

interface NumberListRepository {
    fun observeAll(): Flow<List<NumberEntry>>
    suspend fun add(rawNumber: String, label: String, isEmergency: Boolean): SaveResult
    suspend fun update(id: Long, rawNumber: String, label: String, isEmergency: Boolean): SaveResult
    suspend fun delete(id: Long)
}

/** The whitelist. */
interface TrustedNumbersRepository : NumberListRepository

/** The blacklist. The emergency flag is ignored here. */
interface BlockedNumbersRepository : NumberListRepository
EOF

w $B/domain/repository/SmartRulesRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.SmartRules
import kotlinx.coroutines.flow.Flow

interface SmartRulesRepository {
    val rules: Flow<SmartRules>
    suspend fun get(): SmartRules
    suspend fun set(rules: SmartRules)
}
EOF

w $B/domain/repository/ProfileRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.ProfileSaveResult
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.model.SmartRules
import kotlinx.coroutines.flow.Flow

interface ProfileRepository {
    fun observeAll(): Flow<List<ProtectionProfile>>
    suspend fun save(name: String, mode: ProtectionMode, rules: SmartRules): ProfileSaveResult
    suspend fun delete(id: Long)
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
        mode: ProtectionMode,
        ruleLabel: String? = null
    )

    fun observeTotalCount(): Flow<Int>
    fun observeCountSince(sinceMillis: Long): Flow<Int>
    fun observeRecent(limit: Int): Flow<List<BlockedCall>>
}
EOF

w $B/domain/engine/CallDecisionEngine.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import javax.inject.Inject

/**
 * Pure decision logic. Priority:
 * 1. not an incoming call, or protection OFF -> allow
 * 2. hidden or invalid number                -> allow (cannot be identified safely)
 * 3. emergency number                        -> allow, even if blacklisted
 * 4. Strict: blacklist -> block; whitelist -> allow; saved contact -> allow; else block.
 *    Smart:  the enabled lists in the chosen priority order, then optionally block
 *            callers that are not in Contacts; otherwise allow.
 * Missing Contacts access or a failed lookup never blocks: protection pauses instead.
 */
class CallDecisionEngine @Inject constructor(
    private val contacts: ContactLookupRepository,
    private val numberRules: NumberRuleRepository
) {

    suspend fun decide(
        isIncoming: Boolean,
        number: NormalizedNumber,
        enabled: Boolean,
        mode: ProtectionMode,
        rules: SmartRules = SmartRules()
    ): CallDecision {
        if (!isIncoming) return allow(DecisionReason.NOT_INCOMING_CALL)
        if (!enabled) return allow(DecisionReason.PROTECTION_OFF)

        val valid = when (number) {
            is NormalizedNumber.Valid -> number
            NormalizedNumber.Hidden -> return allow(DecisionReason.HIDDEN_NUMBER)
            NormalizedNumber.Invalid -> return allow(DecisionReason.INVALID_NUMBER)
        }

        val trusted = numberRules.findTrusted(valid)
        if (trusted != null && trusted.isEmergency) {
            return allow(DecisionReason.EMERGENCY_NUMBER, trusted.label)
        }

        return when (mode) {
            ProtectionMode.STRICT -> decideStrict(valid, trusted)
            ProtectionMode.SMART -> decideSmart(valid, trusted, rules)
        }
    }

    private suspend fun decideStrict(
        number: NormalizedNumber.Valid,
        trusted: NumberMatch?
    ): CallDecision {
        val blocked = numberRules.findBlocked(number)
        if (blocked != null) return block(DecisionReason.BLACKLISTED, blocked.label)
        if (trusted != null) return allow(DecisionReason.TRUSTED_NUMBER, trusted.label)
        return decideByContacts(number, DecisionReason.UNSAVED_STRICT)
    }

    private suspend fun decideSmart(
        number: NormalizedNumber.Valid,
        trusted: NumberMatch?,
        rules: SmartRules
    ): CallDecision {
        val blocked = if (rules.blacklistEnabled) numberRules.findBlocked(number) else null
        val allowed = if (rules.whitelistEnabled) trusted else null

        when (rules.listPriority) {
            ListPriority.BLACKLIST_FIRST -> {
                if (blocked != null) return block(DecisionReason.BLACKLISTED, blocked.label)
                if (allowed != null) return allow(DecisionReason.TRUSTED_NUMBER, allowed.label)
            }

            ListPriority.WHITELIST_FIRST -> {
                if (allowed != null) return allow(DecisionReason.TRUSTED_NUMBER, allowed.label)
                if (blocked != null) return block(DecisionReason.BLACKLISTED, blocked.label)
            }
        }

        if (rules.blockUnknownCallers) {
            return decideByContacts(number, DecisionReason.UNKNOWN_CALLER_SMART)
        }
        return allow(DecisionReason.SMART_NO_RULE_MATCHED)
    }

    private suspend fun decideByContacts(
        number: NormalizedNumber.Valid,
        unsavedReason: DecisionReason
    ): CallDecision = when (contacts.lookup(number)) {
        is ContactLookupResult.Saved -> allow(DecisionReason.SAVED_CONTACT)
        ContactLookupResult.NotSaved -> block(unsavedReason)
        ContactLookupResult.PermissionMissing -> allow(DecisionReason.CONTACTS_PERMISSION_MISSING)
        ContactLookupResult.Failed -> allow(DecisionReason.LOOKUP_ERROR)
    }

    private fun allow(reason: DecisionReason, label: String? = null) =
        CallDecision(CallAction.ALLOW, reason, label)

    private fun block(reason: DecisionReason, label: String? = null) =
        CallDecision(CallAction.BLOCK, reason, label)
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
    val createdAtMillis: Long,
    @ColumnInfo(name = "is_emergency", defaultValue = "0")
    val isEmergency: Boolean = false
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
    val mode: String,
    @ColumnInfo(name = "rule_label")
    val ruleLabel: String? = null
)
EOF

w $B/database/entity/ProtectionProfileEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "protection_profiles")
data class ProtectionProfileEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "name")
    val name: String,
    @ColumnInfo(name = "mode")
    val mode: String,
    @ColumnInfo(name = "blacklist_enabled")
    val blacklistEnabled: Boolean,
    @ColumnInfo(name = "whitelist_enabled")
    val whitelistEnabled: Boolean,
    @ColumnInfo(name = "block_unknown")
    val blockUnknown: Boolean,
    @ColumnInfo(name = "list_priority")
    val listPriority: String,
    @ColumnInfo(name = "created_at")
    val createdAtMillis: Long
)
EOF

w $B/database/dao/TrustedNumberDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Update
import `in`.hariom.callguard.database.entity.TrustedNumberEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface TrustedNumberDao {
    @Insert
    suspend fun insert(entity: TrustedNumberEntity): Long

    @Update
    suspend fun update(entity: TrustedNumberEntity)

    @Query("DELETE FROM trusted_numbers WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT * FROM trusted_numbers WHERE id = :id")
    suspend fun findById(id: Long): TrustedNumberEntity?

    @Query("SELECT * FROM trusted_numbers WHERE match_key = :matchKey")
    suspend fun findByMatchKey(matchKey: String): List<TrustedNumberEntity>

    @Query("SELECT * FROM trusted_numbers")
    fun observeAll(): Flow<List<TrustedNumberEntity>>

    @Query("SELECT COUNT(*) FROM trusted_numbers")
    fun observeCount(): Flow<Int>
}
EOF

w $B/database/dao/BlockedNumberDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Update
import `in`.hariom.callguard.database.entity.BlockedNumberEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface BlockedNumberDao {
    @Insert
    suspend fun insert(entity: BlockedNumberEntity): Long

    @Update
    suspend fun update(entity: BlockedNumberEntity)

    @Query("DELETE FROM blocked_numbers WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT * FROM blocked_numbers WHERE id = :id")
    suspend fun findById(id: Long): BlockedNumberEntity?

    @Query("SELECT * FROM blocked_numbers WHERE match_key = :matchKey")
    suspend fun findByMatchKey(matchKey: String): List<BlockedNumberEntity>

    @Query("SELECT * FROM blocked_numbers")
    fun observeAll(): Flow<List<BlockedNumberEntity>>
}
EOF

w $B/database/dao/ProfileDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import `in`.hariom.callguard.database.entity.ProtectionProfileEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface ProfileDao {
    @Insert
    suspend fun insert(entity: ProtectionProfileEntity): Long

    @Query("DELETE FROM protection_profiles WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT COUNT(*) FROM protection_profiles WHERE LOWER(name) = LOWER(:name)")
    suspend fun countByName(name: String): Int

    @Query("SELECT * FROM protection_profiles ORDER BY created_at DESC")
    fun observeAll(): Flow<List<ProtectionProfileEntity>>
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

    /**
     * v2 -> v3: emergency flag on trusted numbers, rule label on blocked calls and the
     * profiles table. Existing rows are kept; new columns get safe defaults.
     */
    val MIGRATION_2_3: Migration = object : Migration(2, 3) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL(
                "ALTER TABLE `trusted_numbers` ADD COLUMN `is_emergency` INTEGER NOT NULL DEFAULT 0"
            )
            db.execSQL("ALTER TABLE `blocked_calls` ADD COLUMN `rule_label` TEXT")
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `protection_profiles` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`name` TEXT NOT NULL, " +
                    "`mode` TEXT NOT NULL, " +
                    "`blacklist_enabled` INTEGER NOT NULL, " +
                    "`whitelist_enabled` INTEGER NOT NULL, " +
                    "`block_unknown` INTEGER NOT NULL, " +
                    "`list_priority` TEXT NOT NULL, " +
                    "`created_at` INTEGER NOT NULL)"
            )
        }
    }
}
EOF

# ================================================================ DATA
w $B/data/rules/NumberMatching.kt <<'EOF'
package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer

/** Exact comparison of a stored number with another one, using the conservative matcher. */
internal fun sameNumber(stored: String, other: NormalizedNumber.Valid): Boolean {
    val storedNumber = PhoneNumberNormalizer.normalize(stored) as? NormalizedNumber.Valid
        ?: return false
    return PhoneNumberNormalizer.areSameNumber(storedNumber, other)
}
EOF

w $B/data/rules/NumberRuleRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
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
    override suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch? =
        blockedDao.findByMatchKey(number.matchKey)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
            ?.let { NumberMatch(it.id, it.label ?: it.normalizedNumber, isEmergency = false) }

    override suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch? {
        val matches = trustedDao.findByMatchKey(number.matchKey)
            .filter { sameNumber(it.normalizedNumber, number) }
        val best = matches.firstOrNull { it.isEmergency } ?: matches.firstOrNull() ?: return null
        return NumberMatch(best.id, best.label ?: best.normalizedNumber, best.isEmergency)
    }

    override fun observeTrustedCount(): Flow<Int> = trustedDao.observeCount()
}
EOF

w $B/data/rules/TrustedNumbersRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.database.entity.TrustedNumberEntity
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class TrustedNumbersRepositoryImpl @Inject constructor(
    private val dao: TrustedNumberDao
) : TrustedNumbersRepository {

    override fun observeAll(): Flow<List<NumberEntry>> =
        dao.observeAll().map { rows -> rows.map { it.toEntry() } }

    override suspend fun add(rawNumber: String, label: String, isEmergency: Boolean): SaveResult {
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val duplicate = dao.findByMatchKey(number.matchKey)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) return SaveResult.Duplicate(duplicate.toEntry())

        val id = dao.insert(
            TrustedNumberEntity(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null },
                createdAtMillis = System.currentTimeMillis(),
                isEmergency = isEmergency
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun update(
        id: Long,
        rawNumber: String,
        label: String,
        isEmergency: Boolean
    ): SaveResult {
        val current = dao.findById(id) ?: return SaveResult.NotFound
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val duplicate = dao.findByMatchKey(number.matchKey)
            .firstOrNull { it.id != id && sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) return SaveResult.Duplicate(duplicate.toEntry())

        dao.update(
            current.copy(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null },
                isEmergency = isEmergency
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun delete(id: Long) = dao.deleteById(id)

    private fun TrustedNumberEntity.toEntry() =
        NumberEntry(id, normalizedNumber, label.orEmpty(), isEmergency, createdAtMillis)
}
EOF

w $B/data/rules/BlockedNumbersRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.entity.BlockedNumberEntity
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class BlockedNumbersRepositoryImpl @Inject constructor(
    private val dao: BlockedNumberDao
) : BlockedNumbersRepository {

    override fun observeAll(): Flow<List<NumberEntry>> =
        dao.observeAll().map { rows -> rows.map { it.toEntry() } }

    override suspend fun add(rawNumber: String, label: String, isEmergency: Boolean): SaveResult {
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val duplicate = dao.findByMatchKey(number.matchKey)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) return SaveResult.Duplicate(duplicate.toEntry())

        val id = dao.insert(
            BlockedNumberEntity(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null },
                createdAtMillis = System.currentTimeMillis()
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun update(
        id: Long,
        rawNumber: String,
        label: String,
        isEmergency: Boolean
    ): SaveResult {
        val current = dao.findById(id) ?: return SaveResult.NotFound
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val duplicate = dao.findByMatchKey(number.matchKey)
            .firstOrNull { it.id != id && sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) return SaveResult.Duplicate(duplicate.toEntry())

        dao.update(
            current.copy(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null }
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun delete(id: Long) = dao.deleteById(id)

    private fun BlockedNumberEntity.toEntry() =
        NumberEntry(id, normalizedNumber, label.orEmpty(), isEmergency = false, createdAtMillis)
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
        mode: ProtectionMode,
        ruleLabel: String?
    ) {
        dao.insert(
            BlockedCallEntity(
                timestampMillis = System.currentTimeMillis(),
                number = number?.canonical,
                reason = reason.name,
                mode = mode.name,
                ruleLabel = ruleLabel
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
                    mode = ProtectionMode.fromName(row.mode),
                    ruleLabel = row.ruleLabel
                )
            }
        }
}
EOF

w $B/data/settings/SmartRulesRepositoryImpl.kt <<'EOF'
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
EOF

w $B/data/profiles/ProfileRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.profiles

import `in`.hariom.callguard.database.dao.ProfileDao
import `in`.hariom.callguard.database.entity.ProtectionProfileEntity
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.ProfileSaveResult
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.ProfileRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class ProfileRepositoryImpl @Inject constructor(
    private val dao: ProfileDao
) : ProfileRepository {

    override fun observeAll(): Flow<List<ProtectionProfile>> =
        dao.observeAll().map { rows -> rows.map { it.toProfile() } }

    override suspend fun save(
        name: String,
        mode: ProtectionMode,
        rules: SmartRules
    ): ProfileSaveResult {
        val cleanName = name.trim()
        if (cleanName.isEmpty()) return ProfileSaveResult.BlankName
        if (dao.countByName(cleanName) > 0) return ProfileSaveResult.DuplicateName

        val id = dao.insert(
            ProtectionProfileEntity(
                name = cleanName,
                mode = mode.name,
                blacklistEnabled = rules.blacklistEnabled,
                whitelistEnabled = rules.whitelistEnabled,
                blockUnknown = rules.blockUnknownCallers,
                listPriority = rules.listPriority.name,
                createdAtMillis = System.currentTimeMillis()
            )
        )
        return ProfileSaveResult.Saved(id)
    }

    override suspend fun delete(id: Long) = dao.deleteById(id)

    private fun ProtectionProfileEntity.toProfile() = ProtectionProfile(
        id = id,
        name = name,
        mode = ProtectionMode.fromName(mode),
        rules = SmartRules(
            blacklistEnabled = blacklistEnabled,
            whitelistEnabled = whitelistEnabled,
            blockUnknownCallers = blockUnknown,
            listPriority = ListPriority.fromName(listPriority)
        ),
        createdAtMillis = createdAtMillis
    )
}
EOF

# ================================================================ FEATURE: WHITELIST / BLACKLIST
w $B/features/lists/NumberListViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.lists

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ListSort
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.number.NumberListFilter
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import `in`.hariom.callguard.domain.repository.NumberListRepository
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class NumberListUiState(
    val entries: List<NumberEntry> = emptyList(),
    val totalCount: Int = 0,
    val sort: ListSort = ListSort.NEWEST
)

abstract class NumberListViewModel(
    private val repository: NumberListRepository
) : ViewModel() {

    private val query = MutableStateFlow("")
    private val sort = MutableStateFlow(ListSort.NEWEST)

    val uiState: StateFlow<NumberListUiState> = combine(
        repository.observeAll(),
        query,
        sort
    ) { all, text, order ->
        NumberListUiState(
            entries = NumberListFilter.apply(all, text, order),
            totalCount = all.size,
            sort = order
        )
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), NumberListUiState())

    fun setQuery(text: String) {
        query.value = text
    }

    fun setSort(order: ListSort) {
        sort.value = order
    }

    suspend fun save(id: Long?, number: String, label: String, isEmergency: Boolean): SaveResult =
        if (id == null) {
            repository.add(number, label, isEmergency)
        } else {
            repository.update(id, number, label, isEmergency)
        }

    fun delete(id: Long) {
        viewModelScope.launch { repository.delete(id) }
    }
}

@HiltViewModel
class WhitelistViewModel @Inject constructor(
    repository: TrustedNumbersRepository
) : NumberListViewModel(repository)

@HiltViewModel
class BlacklistViewModel @Inject constructor(
    repository: BlockedNumbersRepository
) : NumberListViewModel(repository)
EOF

w $B/features/lists/ContactPicker.kt <<'EOF'
package `in`.hariom.callguard.features.lists

import android.content.Context
import android.net.Uri
import android.provider.ContactsContract

class PickedContact(val name: String?, val number: String?)

/**
 * Reads the contact the user chose in Android's own picker. The picker grants temporary
 * access to just that one entry, so no Contacts permission is needed for this.
 */
fun readPickedContact(context: Context, uri: Uri): PickedContact? = try {
    context.contentResolver.query(
        uri,
        arrayOf(
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
            ContactsContract.CommonDataKinds.Phone.NUMBER
        ),
        null,
        null,
        null
    )?.use { cursor ->
        if (cursor.moveToFirst()) PickedContact(cursor.getString(0), cursor.getString(1)) else null
    }
} catch (error: SecurityException) {
    null
}
EOF

w $B/features/lists/NumberListScreen.kt <<'EOF'
@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.lists

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.ContactsContract
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.ListSort
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import kotlinx.coroutines.launch

private val ListSort.label: String
    get() = when (this) {
        ListSort.NEWEST -> "Newest"
        ListSort.OLDEST -> "Oldest"
        ListSort.NAME -> "Name"
        ListSort.NUMBER -> "Number"
    }

@Composable
fun NumberListScreen(
    title: String,
    icon: ImageVector,
    emptyTitle: String,
    emptyDescription: String,
    showEmergencyOption: Boolean,
    viewModel: NumberListViewModel,
    onBack: () -> Unit
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    var query by rememberSaveable { mutableStateOf("") }
    var adding by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<NumberEntry?>(null) }
    var deleting by remember { mutableStateOf<NumberEntry?>(null) }

    LaunchedEffect(query) { viewModel.setQuery(query) }

    ScreenScaffold(title = title, onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            if (state.totalCount > 0) {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    label = { Text("Search name or number") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    ListSort.entries.forEach { option ->
                        FilterChip(
                            selected = state.sort == option,
                            onClick = { viewModel.setSort(option) },
                            label = { Text(option.label) }
                        )
                    }
                }
            }

            Box(modifier = Modifier.weight(1f)) {
                when {
                    state.totalCount == 0 -> Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState()),
                        verticalArrangement = Arrangement.Center
                    ) {
                        EmptyState(icon = icon, title = emptyTitle, description = emptyDescription)
                    }

                    state.entries.isEmpty() -> Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState()),
                        verticalArrangement = Arrangement.Center
                    ) {
                        EmptyState(
                            icon = Icons.Filled.Search,
                            title = "No matches",
                            description = "Nothing in this list matches your search."
                        )
                    }

                    else -> LazyColumn(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        items(state.entries, key = { it.id }) { entry ->
                            EntryCard(
                                entry = entry,
                                onEdit = { editing = entry },
                                onDelete = { deleting = entry }
                            )
                        }
                    }
                }
            }

            Button(
                onClick = { adding = true },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 12.dp)
            ) { Text("Add number") }
        }
    }

    if (adding) {
        EntryDialog(
            initial = null,
            showEmergencyOption = showEmergencyOption,
            onSave = { number, label, emergency ->
                viewModel.save(null, number, label, emergency)
            },
            onDismiss = { adding = false }
        )
    }

    editing?.let { entry ->
        EntryDialog(
            initial = entry,
            showEmergencyOption = showEmergencyOption,
            onSave = { number, label, emergency ->
                viewModel.save(entry.id, number, label, emergency)
            },
            onDismiss = { editing = null }
        )
    }

    deleting?.let { entry ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Remove this number?") },
            text = { Text("${entry.title} will be removed from this list.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.delete(entry.id)
                        deleting = null
                    }
                ) { Text("Remove") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun EntryCard(entry: NumberEntry, onEdit: () -> Unit, onDelete: () -> Unit) {
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier.padding(start = 16.dp, top = 8.dp, bottom = 8.dp, end = 4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = entry.title, style = MaterialTheme.typography.titleMedium)
                if (entry.label.isNotBlank()) {
                    Text(
                        text = entry.number,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                if (entry.isEmergency) {
                    Text(
                        text = "Emergency: always allowed",
                        style = MaterialTheme.typography.labelLarge,
                        color = MaterialTheme.colorScheme.primary
                    )
                }
            }
            IconButton(onClick = onEdit) {
                Icon(Icons.Filled.Edit, contentDescription = "Edit ${entry.title}")
            }
            IconButton(onClick = onDelete) {
                Icon(Icons.Filled.Delete, contentDescription = "Remove ${entry.title}")
            }
        }
    }
}

@Composable
private fun EntryDialog(
    initial: NumberEntry?,
    showEmergencyOption: Boolean,
    onSave: suspend (number: String, label: String, emergency: Boolean) -> SaveResult,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var number by remember { mutableStateOf(initial?.number.orEmpty()) }
    var label by remember { mutableStateOf(initial?.label.orEmpty()) }
    var emergency by remember { mutableStateOf(initial?.isEmergency ?: false) }
    var error by remember { mutableStateOf<String?>(null) }

    val picker = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        val uri = result.data?.data
        if (result.resultCode == Activity.RESULT_OK && uri != null) {
            readPickedContact(context, uri)?.let { picked ->
                number = picked.number.orEmpty()
                if (label.isBlank()) label = picked.name.orEmpty()
                error = null
            }
        }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "Add number" else "Edit number") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                OutlinedTextField(
                    value = number,
                    onValueChange = {
                        number = it
                        error = null
                    },
                    label = { Text("Phone number") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    isError = error != null,
                    supportingText = error?.let { message -> { Text(message) } },
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = label,
                    onValueChange = { label = it },
                    label = { Text("Name (optional)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedButton(
                    onClick = {
                        try {
                            picker.launch(
                                Intent(
                                    Intent.ACTION_PICK,
                                    ContactsContract.CommonDataKinds.Phone.CONTENT_URI
                                )
                            )
                        } catch (notFound: ActivityNotFoundException) {
                            error = "No contacts app was found."
                        }
                    }
                ) { Text("Choose from contacts") }
                if (showEmergencyOption) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Checkbox(checked = emergency, onCheckedChange = { emergency = it })
                        Text(
                            text = "Emergency number: always allowed, even if it is also blacklisted",
                            style = MaterialTheme.typography.bodyMedium
                        )
                    }
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        when (val result = onSave(number, label, emergency)) {
                            is SaveResult.Saved -> onDismiss()
                            is SaveResult.Duplicate ->
                                error = "Already in this list as ${result.existing.title}."
                            SaveResult.InvalidNumber -> error = "Enter a valid phone number."
                            SaveResult.NotFound -> onDismiss()
                        }
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}
EOF

w $B/features/whitelist/WhitelistScreen.kt <<'EOF'
package `in`.hariom.callguard.features.whitelist

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.runtime.Composable
import androidx.hilt.navigation.compose.hiltViewModel
import `in`.hariom.callguard.features.lists.NumberListScreen
import `in`.hariom.callguard.features.lists.WhitelistViewModel

@Composable
fun WhitelistScreen(
    onBack: () -> Unit,
    viewModel: WhitelistViewModel = hiltViewModel()
) {
    NumberListScreen(
        title = "Whitelist",
        icon = Icons.Filled.CheckCircle,
        emptyTitle = "No trusted numbers",
        emptyDescription = "Numbers you add here are allowed to ring. Mark a number as an " +
            "emergency number to allow it even if it is also blacklisted.",
        showEmergencyOption = true,
        viewModel = viewModel,
        onBack = onBack
    )
}
EOF

w $B/features/blacklist/BlacklistScreen.kt <<'EOF'
package `in`.hariom.callguard.features.blacklist

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Block
import androidx.compose.runtime.Composable
import androidx.hilt.navigation.compose.hiltViewModel
import `in`.hariom.callguard.features.lists.BlacklistViewModel
import `in`.hariom.callguard.features.lists.NumberListScreen

@Composable
fun BlacklistScreen(
    onBack: () -> Unit,
    viewModel: BlacklistViewModel = hiltViewModel()
) {
    NumberListScreen(
        title = "Blacklist",
        icon = Icons.Filled.Block,
        emptyTitle = "No blocked numbers",
        emptyDescription = "Numbers you add here are rejected, even if they are saved in " +
            "your contacts. Emergency whitelist numbers are still allowed.",
        showEmergencyOption = false,
        viewModel = viewModel,
        onBack = onBack
    )
}
EOF

# ================================================================ HISTORY: add to lists
w $B/features/history/HistoryViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.history

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn

@HiltViewModel
class HistoryViewModel @Inject constructor(
    blockedCalls: BlockedCallRepository,
    private val whitelist: TrustedNumbersRepository,
    private val blacklist: BlockedNumbersRepository
) : ViewModel() {

    val calls: StateFlow<List<BlockedCall>> = blockedCalls.observeRecent(100)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    suspend fun addToWhitelist(number: String): SaveResult = whitelist.add(number, "", false)

    suspend fun addToBlacklist(number: String): SaveResult = blacklist.add(number, "", false)
}
EOF

w $B/features/history/HistoryScreen.kt <<'EOF'
package `in`.hariom.callguard.features.history

import android.widget.Toast
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.History
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.ui.components.BlockedCallRow
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import kotlinx.coroutines.launch

@Composable
fun HistoryScreen(viewModel: HistoryViewModel = hiltViewModel()) {
    val calls by viewModel.calls.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    fun report(result: SaveResult, listName: String) {
        val message = when (result) {
            is SaveResult.Saved -> "Added to the $listName"
            is SaveResult.Duplicate -> "Already on the $listName"
            else -> "This number cannot be added"
        }
        Toast.makeText(context, message, Toast.LENGTH_SHORT).show()
    }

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
                    PremiumCard {
                        BlockedCallRow(call = call)
                        val number = call.number
                        if (number != null) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 8.dp),
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                TextButton(
                                    onClick = {
                                        scope.launch {
                                            report(viewModel.addToWhitelist(number), "whitelist")
                                        }
                                    }
                                ) { Text("Add to whitelist") }
                                TextButton(
                                    onClick = {
                                        scope.launch {
                                            report(viewModel.addToBlacklist(number), "blacklist")
                                        }
                                    }
                                ) { Text("Add to blacklist") }
                            }
                        }
                    }
                }
            }
        }
    }
}
EOF

# ================================================================ FEATURE: SMART RULES + PROFILES (Protection screen)
w $B/features/protection/SmartRulesViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.protection

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class SmartRulesViewModel @Inject constructor(
    private val repository: SmartRulesRepository
) : ViewModel() {

    val rules: StateFlow<SmartRules> = repository.rules
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SmartRules())

    fun setBlacklistEnabled(enabled: Boolean) = update { it.copy(blacklistEnabled = enabled) }

    fun setWhitelistEnabled(enabled: Boolean) = update { it.copy(whitelistEnabled = enabled) }

    fun setBlockUnknownCallers(enabled: Boolean) = update { it.copy(blockUnknownCallers = enabled) }

    fun setListPriority(priority: ListPriority) = update { it.copy(listPriority = priority) }

    /** Every change is saved immediately; rules are never changed by anything but the user. */
    private fun update(transform: (SmartRules) -> SmartRules) {
        viewModelScope.launch { repository.set(transform(repository.get())) }
    }
}
EOF

w $B/features/protection/SmartRulesSection.kt <<'EOF'
package `in`.hariom.callguard.features.protection

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.ContactsPermissionStatus
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.features.setup.SetupViewModel
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.SectionHeader

@Composable
fun SmartRulesSection(
    viewModel: SmartRulesViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel()
) {
    val rules by viewModel.rules.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()

    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        SectionHeader("Smart mode rules")
        Text(
            text = "These rules apply in Smart mode. Strict mode always uses your emergency " +
                "numbers, blacklist, whitelist and saved contacts.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        PremiumCard {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                RuleSwitch(
                    title = "Block blacklisted numbers",
                    description = "Numbers on your blacklist are rejected.",
                    checked = rules.blacklistEnabled,
                    onChange = viewModel::setBlacklistEnabled
                )
                RuleSwitch(
                    title = "Allow whitelisted numbers",
                    description = "Numbers on your whitelist always ring.",
                    checked = rules.whitelistEnabled,
                    onChange = viewModel::setWhitelistEnabled
                )
                RuleSwitch(
                    title = "Block callers not in contacts",
                    description = "Unknown numbers are rejected. Needs Contacts access.",
                    checked = rules.blockUnknownCallers,
                    onChange = viewModel::setBlockUnknownCallers
                )
                if (rules.blockUnknownCallers && readiness.contacts != ContactsPermissionStatus.GRANTED) {
                    Text(
                        text = "Contacts access is off, so this rule cannot block anything " +
                            "until you allow it in setup.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.error
                    )
                }

                Text("If a number is on both lists", style = MaterialTheme.typography.titleMedium)
                PriorityOption(
                    label = "Blacklist wins: the call is blocked",
                    selected = rules.listPriority == ListPriority.BLACKLIST_FIRST,
                    onSelect = { viewModel.setListPriority(ListPriority.BLACKLIST_FIRST) }
                )
                PriorityOption(
                    label = "Whitelist wins: the call is allowed",
                    selected = rules.listPriority == ListPriority.WHITELIST_FIRST,
                    onSelect = { viewModel.setListPriority(ListPriority.WHITELIST_FIRST) }
                )
            }
        }
    }
}

@Composable
private fun RuleSwitch(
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
private fun PriorityOption(label: String, selected: Boolean, onSelect: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .selectable(selected = selected, role = Role.RadioButton, onClick = onSelect),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        RadioButton(selected = selected, onClick = null)
        Text(text = label, style = MaterialTheme.typography.bodyLarge)
    }
}
EOF

w $B/features/protection/ProfilesViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.protection

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ProfileSaveResult
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.repository.ProfileRepository
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class ProfilesViewModel @Inject constructor(
    private val profiles: ProfileRepository,
    private val settings: SettingsRepository,
    private val smartRules: SmartRulesRepository
) : ViewModel() {

    val all: StateFlow<List<ProtectionProfile>> = profiles.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    /** Saves the mode and Smart rules that are active right now under [name]. */
    suspend fun saveCurrent(name: String): ProfileSaveResult =
        profiles.save(name, settings.protectionMode.first(), smartRules.get())

    /**
     * Applies the profile's Smart rules, then asks [onApplyMode] to switch the mode so the
     * Strict warning still appears when it should. The ON/OFF switch is never touched.
     */
    fun apply(profile: ProtectionProfile, onApplyMode: (ProtectionMode) -> Unit) {
        viewModelScope.launch {
            smartRules.set(profile.rules)
            onApplyMode(profile.mode)
        }
    }

    fun delete(id: Long) {
        viewModelScope.launch { profiles.delete(id) }
    }
}
EOF

w $B/features/protection/ProfilesSection.kt <<'EOF'
package `in`.hariom.callguard.features.protection

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.ProfileSaveResult
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.SectionHeader
import kotlinx.coroutines.launch

private fun ProtectionProfile.summary(): String =
    if (mode == ProtectionMode.STRICT) {
        "Strict mode"
    } else {
        buildString {
            append("Smart mode")
            append(if (rules.blacklistEnabled) ", blacklist on" else ", blacklist off")
            append(if (rules.whitelistEnabled) ", whitelist on" else ", whitelist off")
            if (rules.blockUnknownCallers) append(", unknown callers blocked")
        }
    }

@Composable
fun ProfilesSection(
    onApplyMode: (ProtectionMode) -> Unit,
    viewModel: ProfilesViewModel = hiltViewModel()
) {
    val profiles by viewModel.all.collectAsStateWithLifecycle()
    var saving by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf<ProtectionProfile?>(null) }

    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        SectionHeader("Profiles")
        PremiumCard {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                if (profiles.isEmpty()) {
                    Text(
                        text = "No profiles yet. Save your current mode and rules to reuse " +
                            "them later.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                profiles.forEach { profile ->
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(profile.name, style = MaterialTheme.typography.titleMedium)
                            Text(
                                text = profile.summary(),
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        TextButton(onClick = { viewModel.apply(profile, onApplyMode) }) {
                            Text("Apply")
                        }
                        IconButton(onClick = { deleting = profile }) {
                            Icon(Icons.Filled.Delete, contentDescription = "Delete ${profile.name}")
                        }
                    }
                }
                OutlinedButton(onClick = { saving = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Save current settings as profile")
                }
            }
        }
    }

    if (saving) {
        SaveProfileDialog(
            onSave = { name -> viewModel.saveCurrent(name) },
            onDismiss = { saving = false }
        )
    }

    deleting?.let { profile ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Delete profile?") },
            text = { Text("\"${profile.name}\" will be deleted. Your current rules are not changed.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.delete(profile.id)
                        deleting = null
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun SaveProfileDialog(
    onSave: suspend (String) -> ProfileSaveResult,
    onDismiss: () -> Unit
) {
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Save profile") },
        text = {
            OutlinedTextField(
                value = name,
                onValueChange = {
                    name = it
                    error = null
                },
                label = { Text("Profile name") },
                singleLine = true,
                isError = error != null,
                supportingText = error?.let { message -> { Text(message) } }
            )
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        when (onSave(name)) {
                            is ProfileSaveResult.Saved -> onDismiss()
                            ProfileSaveResult.BlankName -> error = "Enter a name."
                            ProfileSaveResult.DuplicateName -> error = "A profile with this name exists."
                        }
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}
EOF

# ================================================================ TESTS
w $T/domain/engine/CallDecisionEngineTest.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules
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
        private val trusted: Set<String> = emptySet(),
        private val emergency: Set<String> = emptySet()
    ) : NumberRuleRepository {
        override suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch? =
            if (number.canonical in blocked) NumberMatch(1, "Spammer", false) else null

        override suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch? = when {
            number.canonical in emergency -> NumberMatch(2, "Doctor", true)
            number.canonical in trusted -> NumberMatch(3, "Friend", false)
            else -> null
        }

        override fun observeTrustedCount(): Flow<Int> = flowOf(trusted.size + emergency.size)
    }

    private val caller = "+919876543210"

    private fun number(raw: String): NormalizedNumber = PhoneNumberNormalizer.normalize(raw)

    private fun decide(
        contacts: FakeContacts,
        rules: FakeRules = FakeRules(),
        number: NormalizedNumber = number(caller),
        enabled: Boolean = true,
        mode: ProtectionMode = ProtectionMode.STRICT,
        incoming: Boolean = true,
        smart: SmartRules = SmartRules()
    ) = runBlocking {
        CallDecisionEngine(contacts, rules).decide(incoming, number, enabled, mode, smart)
    }

    // ---- Strict mode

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
        val result = decide(contacts, FakeRules(trusted = setOf(caller)))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.TRUSTED_NUMBER, result.reason)
        assertEquals("Friend", result.ruleLabel)
        assertEquals(0, contacts.lookups)
    }

    @Test
    fun blacklistedSavedNumber_isBlocked() {
        val contacts = FakeContacts(ContactLookupResult.Saved("Asha"))
        val result = decide(contacts, FakeRules(blocked = setOf(caller)))
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
        assertEquals("Spammer", result.ruleLabel)
    }

    @Test
    fun strict_blacklist_beatsWhitelist() {
        val rules = FakeRules(blocked = setOf(caller), trusted = setOf(caller))
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), rules)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
    }

    @Test
    fun strict_missingContactsPermission_pausesInsteadOfBlocking() {
        val result = decide(FakeContacts(ContactLookupResult.PermissionMissing))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.CONTACTS_PERMISSION_MISSING, result.reason)
    }

    @Test
    fun strict_lookupFailure_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.Failed))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.LOOKUP_ERROR, result.reason)
    }

    // ---- Shared behaviour

    @Test
    fun privateNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), number = NormalizedNumber.Hidden)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.HIDDEN_NUMBER, result.reason)
    }

    @Test
    fun invalidNumber_isAllowed() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), number = NormalizedNumber.Invalid)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.INVALID_NUMBER, result.reason)
    }

    @Test
    fun protectionOff_allowsEvenBlacklistedNumbers() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf(caller)),
            enabled = false
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.PROTECTION_OFF, result.reason)
    }

    @Test
    fun outgoingCall_isNeverBlocked() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf(caller)),
            incoming = false
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.NOT_INCOMING_CALL, result.reason)
    }

    // ---- Emergency numbers

    @Test
    fun emergencyNumber_beatsBlacklist_inStrictMode() {
        val rules = FakeRules(blocked = setOf(caller), emergency = setOf(caller))
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), rules)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.EMERGENCY_NUMBER, result.reason)
    }

    @Test
    fun emergencyNumber_beatsBlacklist_inSmartMode() {
        val rules = FakeRules(blocked = setOf(caller), emergency = setOf(caller))
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), rules, mode = ProtectionMode.SMART)
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.EMERGENCY_NUMBER, result.reason)
    }

    // ---- Smart mode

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
            FakeRules(blocked = setOf(caller)),
            mode = ProtectionMode.SMART
        )
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.BLACKLISTED, result.reason)
    }

    @Test
    fun smart_blacklistToggleOff_letsBlacklistedNumberThrough() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(blocked = setOf(caller)),
            mode = ProtectionMode.SMART,
            smart = SmartRules(blacklistEnabled = false)
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.SMART_NO_RULE_MATCHED, result.reason)
    }

    @Test
    fun smart_whitelistToggleOff_ignoresWhitelist() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            FakeRules(trusted = setOf(caller)),
            mode = ProtectionMode.SMART,
            smart = SmartRules(whitelistEnabled = false, blockUnknownCallers = true)
        )
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.UNKNOWN_CALLER_SMART, result.reason)
    }

    @Test
    fun smart_numberOnBothLists_followsThePriority() {
        val rules = FakeRules(blocked = setOf(caller), trusted = setOf(caller))
        val blacklistFirst = decide(
            FakeContacts(ContactLookupResult.NotSaved), rules, mode = ProtectionMode.SMART,
            smart = SmartRules(listPriority = ListPriority.BLACKLIST_FIRST)
        )
        val whitelistFirst = decide(
            FakeContacts(ContactLookupResult.NotSaved), rules, mode = ProtectionMode.SMART,
            smart = SmartRules(listPriority = ListPriority.WHITELIST_FIRST)
        )
        assertEquals(DecisionReason.BLACKLISTED, blacklistFirst.reason)
        assertEquals(DecisionReason.TRUSTED_NUMBER, whitelistFirst.reason)
    }

    @Test
    fun smart_blockUnknown_blocksUnsavedAndAllowsSaved() {
        val smart = SmartRules(blockUnknownCallers = true)
        val unsaved = decide(
            FakeContacts(ContactLookupResult.NotSaved), mode = ProtectionMode.SMART, smart = smart
        )
        val saved = decide(
            FakeContacts(ContactLookupResult.Saved("Asha")), mode = ProtectionMode.SMART, smart = smart
        )
        assertEquals(DecisionReason.UNKNOWN_CALLER_SMART, unsaved.reason)
        assertEquals(CallAction.BLOCK, unsaved.action)
        assertEquals(DecisionReason.SAVED_CONTACT, saved.reason)
    }

    @Test
    fun smart_blockUnknown_withoutContactsPermission_pausesInsteadOfBlocking() {
        val result = decide(
            FakeContacts(ContactLookupResult.PermissionMissing),
            mode = ProtectionMode.SMART,
            smart = SmartRules(blockUnknownCallers = true)
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.CONTACTS_PERMISSION_MISSING, result.reason)
    }
}
EOF

w $T/domain/number/NumberListFilterTest.kt <<'EOF'
package `in`.hariom.callguard.domain.number

import `in`.hariom.callguard.domain.model.ListSort
import `in`.hariom.callguard.domain.model.NumberEntry
import org.junit.Assert.assertEquals
import org.junit.Test

class NumberListFilterTest {

    private val asha = NumberEntry(1, "+919876543210", "Asha", false, 100)
    private val ravi = NumberEntry(2, "+14155550100", "ravi", false, 300)
    private val unnamed = NumberEntry(3, "+442071234567", "", false, 200)
    private val all = listOf(asha, ravi, unnamed)

    private fun ids(list: List<NumberEntry>) = list.map { it.id }

    @Test
    fun emptyQuery_keepsEverything() {
        assertEquals(3, NumberListFilter.apply(all, "  ", ListSort.NEWEST).size)
    }

    @Test
    fun searchByName_isCaseInsensitive() {
        assertEquals(listOf(2L), ids(NumberListFilter.apply(all, "RAVI", ListSort.NEWEST)))
    }

    @Test
    fun searchByDigits_ignoresFormatting() {
        assertEquals(listOf(1L), ids(NumberListFilter.apply(all, "98765 43", ListSort.NEWEST)))
        assertEquals(listOf(2L), ids(NumberListFilter.apply(all, "(415) 555", ListSort.NEWEST)))
    }

    @Test
    fun noMatch_returnsEmpty() {
        assertEquals(emptyList<Long>(), ids(NumberListFilter.apply(all, "zzz", ListSort.NEWEST)))
    }

    @Test
    fun sortNewestAndOldest_useCreationTime() {
        assertEquals(listOf(2L, 3L, 1L), ids(NumberListFilter.apply(all, "", ListSort.NEWEST)))
        assertEquals(listOf(1L, 3L, 2L), ids(NumberListFilter.apply(all, "", ListSort.OLDEST)))
    }

    @Test
    fun sortByName_putsUnnamedLast() {
        assertEquals(listOf(1L, 2L, 3L), ids(NumberListFilter.apply(all, "", ListSort.NAME)))
    }

    @Test
    fun sortByNumber_isAlphabeticalOnTheCanonicalNumber() {
        assertEquals(listOf(2L, 3L, 1L), ids(NumberListFilter.apply(all, "", ListSort.NUMBER)))
    }
}
EOF

echo
echo "Phase 4 files created. Next: commit, push and watch the build."
