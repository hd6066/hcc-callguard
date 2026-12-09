#!/usr/bin/env bash
# HCC CALLGUARD - Phase 6 generator (Blocked Call History).
# Run from the repo root (~/hcc-callguard) after the Phase 5 build has passed.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/domain/firewall" ]; then
  echo "ERROR: Phase 5 files not found. Run this inside ~/hcc-callguard."; exit 1
fi
if [ -f "$B/domain/model/BlockedCallFilter.kt" ]; then
  echo "ERROR: Phase 6 already applied. Not overwriting."; exit 1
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

sed -i 's/?.toIntOrNull() ?: 7$/?.toIntOrNull() ?: 8/; s/?: "0.7.0"$/?: "0.8.0"/' app/build.gradle.kts

# ================================================================ EDITS TO EXISTING FILES
# ---- Room: schema v5
rep $B/database/CallGuardMigrations.kt <<'EOF'
    /** v3 -> v4: adds the firewall rules table. Existing data is untouched. */
@@@@
    /**
     * v4 -> v5: rule id and contact name on blocked calls, plus indexes for the history
     * filters. Existing rows are kept.
     */
    val MIGRATION_4_5: Migration = object : Migration(4, 5) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL("ALTER TABLE `blocked_calls` ADD COLUMN `rule_id` TEXT")
            db.execSQL("ALTER TABLE `blocked_calls` ADD COLUMN `contact_name` TEXT")
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_blocked_calls_reason` " +
                    "ON `blocked_calls` (`reason`)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_blocked_calls_number` " +
                    "ON `blocked_calls` (`number`)"
            )
        }
    }

    /** v3 -> v4: adds the firewall rules table. Existing data is untouched. */
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
    version = 4,
@@@@
    version = 5,
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
                CallGuardMigrations.MIGRATION_3_4
@@@@
                CallGuardMigrations.MIGRATION_3_4,
                CallGuardMigrations.MIGRATION_4_5
EOF

# ---- Blacklist: remove a number (used by "Unblock")
rep $B/domain/repository/NumberListRepository.kt <<'EOF'
interface BlockedNumbersRepository : NumberListRepository
@@@@
interface BlockedNumbersRepository : NumberListRepository {
    /** Removes the number from the blacklist. Returns true if it was there. */
    suspend fun removeNumber(rawNumber: String): Boolean
}
EOF

rep $B/data/rules/BlockedNumbersRepositoryImpl.kt <<'EOF'
    private fun BlockedNumberEntity.toEntry() =
@@@@
    override suspend fun removeNumber(rawNumber: String): Boolean {
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return false
        val matches = dao.findByMatchKey(number.matchKey)
            .filter { sameNumber(it.normalizedNumber, number) }
        matches.forEach { dao.deleteById(it.id) }
        return matches.isNotEmpty()
    }

    private fun BlockedNumberEntity.toEntry() =
EOF

# ---- Service: record the rule id and, for blacklisted saved contacts, the contact name
rep $B/service/HccCallScreeningService.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
@@@@
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
    @Inject lateinit var repeatedCalls: RepeatedCallTracker
@@@@
    @Inject lateinit var repeatedCalls: RepeatedCallTracker
    @Inject lateinit var contactLookup: ContactLookupRepository
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
                    ruleLabel = decision.ruleLabel
                )
@@@@
                    ruleLabel = decision.ruleLabel,
                    ruleId = decision.ruleId,
                    contactName = contactNameFor(number, decision)
                )
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
    private fun presentationOf(details: Call.Details): CallerIdPresentation =
@@@@
    /**
     * Only a blacklisted number can also be a saved contact, so that is the only case where a
     * name is looked up. It is stored with the record so the history stays readable.
     */
    private suspend fun contactNameFor(number: NormalizedNumber, decision: CallDecision): String? {
        if (decision.reason != DecisionReason.BLACKLISTED || number !is NormalizedNumber.Valid) {
            return null
        }
        return (contactLookup.lookup(number) as? ContactLookupResult.Saved)?.displayName
    }

    private fun presentationOf(details: Call.Details): CallerIdPresentation =
EOF

rep README.md <<'EOF'
Automation, analytics and backup screens show empty states until their phases are built.
@@@@
**Phase 6: blocked call history.** Every call HCC CALLGUARD blocks is recorded on the device
with the time, number (or "Hidden number"), reason, active mode, the rule that decided and,
for a blacklisted saved contact, the contact's name. Search, date and reason filters, a
per-number filter, newest/oldest sorting, delete one or all, add a number to the whitelist
or blacklist, unblock, and CSV export through Android's file picker. Allowed calls are never
recorded, no call log permission is used, and SIM information is not recorded because
Android does not expose it reliably to a screening app without an extra permission.
Automation, analytics and backup screens show empty states until their phases are built.
EOF

rep CHANGELOG.md <<'EOF'
## [0.7.0] - Phase 5
@@@@
## [0.8.0] - Phase 6

### Added
- Blocked call history with search, date filters (today, 7 days, 30 days), reason filters,
  a per-number filter and newest/oldest sorting.
- Delete one record, clear the whole history (with confirmation).
- Add a blocked number to the whitelist or blacklist, or unblock it (removes it from the
  blacklist and adds it to the whitelist), each after an explicit action.
- CSV export of the filtered history through Android's file picker (no storage permission).
  Free-text fields are protected against spreadsheet formula injection.
- Each record stores the rule identifier and, for blacklisted saved contacts, the contact name.
- Room schema v5 with real migration and indexes on reason and number.
- Unit tests for the CSV export, date ranges and rule identifiers.

### Notes
- Only blocked calls are recorded. SIM information is not recorded (not reliably available
  without READ_PHONE_STATE, which is not requested).

## [0.7.0] - Phase 5
EOF

# ================================================================ DOMAIN
w $B/domain/model/BlockedCall.kt <<'EOF'
package `in`.hariom.callguard.domain.model

data class BlockedCall(
    val id: Long,
    val timestampMillis: Long,
    val number: String?,
    val reason: DecisionReason,
    val mode: ProtectionMode,
    val ruleLabel: String? = null,
    val ruleId: String? = null,
    val contactName: String? = null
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
    FIREWALL_RULE,
    FIREWALL_HIDDEN,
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

/**
 * [ruleLabel] is the name the user sees; [ruleId] is a stable identifier for the rule that
 * decided, such as "blacklist:5", "firewall:2", "strict:unsaved" or "smart:unknown".
 */
data class CallDecision(
    val action: CallAction,
    val reason: DecisionReason,
    val ruleLabel: String? = null,
    val ruleId: String? = null
)
EOF

w $B/domain/model/BlockedCallFilter.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import java.time.Instant
import java.time.ZoneId

enum class DateRange {
    ALL,
    TODAY,
    LAST_7_DAYS,
    LAST_30_DAYS;

    /** Earliest timestamp, in epoch milliseconds, that belongs to this range. */
    fun sinceMillis(nowMillis: Long, zone: ZoneId): Long = when (this) {
        ALL -> 0L
        TODAY -> Instant.ofEpochMilli(nowMillis).atZone(zone).toLocalDate()
            .atStartOfDay(zone).toInstant().toEpochMilli()
        LAST_7_DAYS -> nowMillis - 7L * DAY_MILLIS
        LAST_30_DAYS -> nowMillis - 30L * DAY_MILLIS
    }

    private companion object {
        const val DAY_MILLIS = 24L * 60 * 60 * 1000
    }
}

data class BlockedCallFilter(
    val query: String = "",
    val dateRange: DateRange = DateRange.ALL,
    val reasons: Set<DecisionReason> = emptySet(),
    val number: String? = null,
    val newestFirst: Boolean = true
) {
    val isActive: Boolean
        get() = query.isNotBlank() || dateRange != DateRange.ALL || reasons.isNotEmpty() || number != null
}
EOF

w $B/domain/export/BlockedCallCsv.kt <<'EOF'
package `in`.hariom.callguard.domain.export

import `in`.hariom.callguard.domain.model.BlockedCall
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

object BlockedCallCsv {

    const val HEADER = "date_time,timestamp_millis,number,contact_name,reason,mode,rule_id,rule_label"

    private const val NEW_LINE = "\r\n"

    fun build(calls: List<BlockedCall>, zone: ZoneId = ZoneId.systemDefault()): String {
        val formatter = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss").withZone(zone)
        val builder = StringBuilder(HEADER).append(NEW_LINE)
        calls.forEach { call ->
            val fields = listOf(
                escape(formatter.format(Instant.ofEpochMilli(call.timestampMillis)), generated = true),
                call.timestampMillis.toString(),
                escape(call.number, generated = true),
                escape(call.contactName),
                escape(call.reason.name, generated = true),
                escape(call.mode.name, generated = true),
                escape(call.ruleId, generated = true),
                escape(call.ruleLabel)
            )
            builder.append(fields.joinToString(",")).append(NEW_LINE)
        }
        return builder.toString()
    }

    /**
     * Quotes fields that need it. Text the user typed (names, rule labels) is also prefixed
     * with an apostrophe when it starts with a character a spreadsheet would treat as a
     * formula. [generated] values are produced by the app and are always safe.
     */
    fun escape(value: String?, generated: Boolean = false): String {
        if (value.isNullOrEmpty()) return ""
        var text: String = value
        if (!generated && text[0] in FORMULA_STARTS) text = "'$text"
        val needsQuotes = text.any { it == ',' || it == '"' || it == '\n' || it == '\r' }
        return if (needsQuotes) "\"" + text.replace("\"", "\"\"") + "\"" else text
    }

    private const val FORMULA_STARTS = "=+-@\t\r"
}
EOF

w $B/domain/repository/BlockedCallRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import kotlinx.coroutines.flow.Flow

interface BlockedCallRepository {
    suspend fun record(
        number: NormalizedNumber.Valid?,
        reason: DecisionReason,
        mode: ProtectionMode,
        ruleLabel: String? = null,
        ruleId: String? = null,
        contactName: String? = null
    )

    fun observeTotalCount(): Flow<Int>
    fun observeCountSince(sinceMillis: Long): Flow<Int>
    fun observeRecent(limit: Int): Flow<List<BlockedCall>>

    fun observeFiltered(filter: BlockedCallFilter, limit: Int): Flow<List<BlockedCall>>
    fun observeFilteredCount(filter: BlockedCallFilter): Flow<Int>

    /** Every record that matches the filter, in the filter's order. Used for export. */
    suspend fun getFiltered(filter: BlockedCallFilter): List<BlockedCall>

    suspend fun delete(id: Long)
    suspend fun clearAll()
}
EOF

w $B/domain/engine/CallDecisionEngine.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.firewall.CallerIdPresentation
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallMatcher
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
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
 * 2. no number: the caller-ID firewall rules decide (both modes); otherwise allow
 * 3. invalid number                          -> allow (cannot be identified safely)
 * 4. emergency number                        -> allow, even if blacklisted
 * 5. Strict: blacklist -> block; whitelist -> allow; saved contact -> allow; else block.
 *    Smart:  the enabled lists in the chosen priority order, then firewall number rules,
 *            then optionally block callers that are not in Contacts; otherwise allow.
 * A firewall number rule never blocks a saved contact. Missing Contacts access or a failed
 * lookup never blocks: protection pauses instead. Every decision names the rule behind it.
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
        rules: SmartRules = SmartRules(),
        firewall: FirewallInput = FirewallInput()
    ): CallDecision {
        if (!isIncoming) return allow(DecisionReason.NOT_INCOMING_CALL)
        if (!enabled) return allow(DecisionReason.PROTECTION_OFF)

        val valid = when (number) {
            is NormalizedNumber.Valid -> number
            NormalizedNumber.Hidden -> return decideHidden(firewall)
            NormalizedNumber.Invalid -> return allow(DecisionReason.INVALID_NUMBER)
        }

        val trusted = numberRules.findTrusted(valid)
        if (trusted != null && trusted.isEmergency) {
            return allow(DecisionReason.EMERGENCY_NUMBER, trusted.label, whitelistId(trusted))
        }

        return when (mode) {
            ProtectionMode.STRICT -> decideStrict(valid, trusted)
            ProtectionMode.SMART -> decideSmart(valid, trusted, rules, firewall)
        }
    }

    /** Hidden callers are allowed unless the user turned on a matching caller-ID rule. */
    private fun decideHidden(firewall: FirewallInput): CallDecision {
        val wanted = when (firewall.presentation) {
            CallerIdPresentation.RESTRICTED -> FirewallRuleType.HIDDEN_PRIVATE
            CallerIdPresentation.PAYPHONE -> null
            CallerIdPresentation.UNKNOWN,
            CallerIdPresentation.ALLOWED -> FirewallRuleType.HIDDEN_UNAVAILABLE
        }
        val rule = wanted?.let { type ->
            firewall.rules.filter { it.enabled && it.type == type }.minByOrNull { it.priority }
        }
        return if (rule != null) {
            block(DecisionReason.FIREWALL_HIDDEN, rule.name, "firewall:${rule.id}")
        } else {
            allow(DecisionReason.HIDDEN_NUMBER)
        }
    }

    private suspend fun decideStrict(
        number: NormalizedNumber.Valid,
        trusted: NumberMatch?
    ): CallDecision {
        val blocked = numberRules.findBlocked(number)
        if (blocked != null) {
            return block(DecisionReason.BLACKLISTED, blocked.label, blacklistId(blocked))
        }
        if (trusted != null) {
            return allow(DecisionReason.TRUSTED_NUMBER, trusted.label, whitelistId(trusted))
        }
        return decideByContacts(number, DecisionReason.UNSAVED_STRICT, null, "strict:unsaved")
    }

    private suspend fun decideSmart(
        number: NormalizedNumber.Valid,
        trusted: NumberMatch?,
        rules: SmartRules,
        firewall: FirewallInput
    ): CallDecision {
        val blocked = if (rules.blacklistEnabled) numberRules.findBlocked(number) else null
        val allowed = if (rules.whitelistEnabled) trusted else null

        when (rules.listPriority) {
            ListPriority.BLACKLIST_FIRST -> {
                if (blocked != null) {
                    return block(DecisionReason.BLACKLISTED, blocked.label, blacklistId(blocked))
                }
                if (allowed != null) {
                    return allow(DecisionReason.TRUSTED_NUMBER, allowed.label, whitelistId(allowed))
                }
            }

            ListPriority.WHITELIST_FIRST -> {
                if (allowed != null) {
                    return allow(DecisionReason.TRUSTED_NUMBER, allowed.label, whitelistId(allowed))
                }
                if (blocked != null) {
                    return block(DecisionReason.BLACKLISTED, blocked.label, blacklistId(blocked))
                }
            }
        }

        val firewallRule = FirewallMatcher.firstMatch(number, firewall)
        if (firewallRule != null) {
            return decideByContacts(
                number = number,
                unsavedReason = DecisionReason.FIREWALL_RULE,
                unsavedLabel = firewallRule.name,
                unsavedRuleId = "firewall:${firewallRule.id}"
            )
        }

        if (rules.blockUnknownCallers) {
            return decideByContacts(number, DecisionReason.UNKNOWN_CALLER_SMART, null, "smart:unknown")
        }
        return allow(DecisionReason.SMART_NO_RULE_MATCHED)
    }

    private suspend fun decideByContacts(
        number: NormalizedNumber.Valid,
        unsavedReason: DecisionReason,
        unsavedLabel: String?,
        unsavedRuleId: String?
    ): CallDecision = when (contacts.lookup(number)) {
        is ContactLookupResult.Saved -> allow(DecisionReason.SAVED_CONTACT)
        ContactLookupResult.NotSaved -> block(unsavedReason, unsavedLabel, unsavedRuleId)
        ContactLookupResult.PermissionMissing -> allow(DecisionReason.CONTACTS_PERMISSION_MISSING)
        ContactLookupResult.Failed -> allow(DecisionReason.LOOKUP_ERROR)
    }

    private fun blacklistId(match: NumberMatch) = "blacklist:${match.id}"

    private fun whitelistId(match: NumberMatch) = "whitelist:${match.id}"

    private fun allow(reason: DecisionReason, label: String? = null, ruleId: String? = null) =
        CallDecision(CallAction.ALLOW, reason, label, ruleId)

    private fun block(reason: DecisionReason, label: String? = null, ruleId: String? = null) =
        CallDecision(CallAction.BLOCK, reason, label, ruleId)
}
EOF

# ================================================================ DATABASE
w $B/database/entity/BlockedCallEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "blocked_calls",
    indices = [
        Index(value = ["timestamp"]),
        Index(value = ["reason"]),
        Index(value = ["number"])
    ]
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
    val ruleLabel: String? = null,
    @ColumnInfo(name = "rule_id")
    val ruleId: String? = null,
    @ColumnInfo(name = "contact_name")
    val contactName: String? = null
)
EOF

w $B/database/dao/BlockedCallDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import kotlinx.coroutines.flow.Flow

/**
 * Shared filter. [query] must already be lower case. Text is matched with instr() rather than
 * LIKE, so a typed % or _ is just a character. An empty reason list means "all reasons".
 */
internal const val BLOCKED_CALL_FILTER =
    "timestamp >= :fromMillis " +
        "AND (:noReasons = 1 OR reason IN (:reasons)) " +
        "AND (:number IS NULL OR number = :number) " +
        "AND (:query = '' " +
        "OR instr(lower(COALESCE(number, '')), :query) > 0 " +
        "OR instr(lower(COALESCE(contact_name, '')), :query) > 0 " +
        "OR instr(lower(COALESCE(rule_label, '')), :query) > 0)"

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

    @Query("SELECT * FROM blocked_calls WHERE $BLOCKED_CALL_FILTER ORDER BY timestamp DESC LIMIT :limit")
    fun observeFilteredNewest(
        fromMillis: Long,
        noReasons: Int,
        reasons: List<String>,
        number: String?,
        query: String,
        limit: Int
    ): Flow<List<BlockedCallEntity>>

    @Query("SELECT * FROM blocked_calls WHERE $BLOCKED_CALL_FILTER ORDER BY timestamp ASC LIMIT :limit")
    fun observeFilteredOldest(
        fromMillis: Long,
        noReasons: Int,
        reasons: List<String>,
        number: String?,
        query: String,
        limit: Int
    ): Flow<List<BlockedCallEntity>>

    @Query("SELECT COUNT(*) FROM blocked_calls WHERE $BLOCKED_CALL_FILTER")
    fun observeFilteredCount(
        fromMillis: Long,
        noReasons: Int,
        reasons: List<String>,
        number: String?,
        query: String
    ): Flow<Int>

    @Query("DELETE FROM blocked_calls WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("DELETE FROM blocked_calls")
    suspend fun clearAll()
}
EOF

# ================================================================ DATA
w $B/data/blocked/BlockedCallRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.blocked

import `in`.hariom.callguard.database.dao.BlockedCallDao
import `in`.hariom.callguard.database.entity.BlockedCallEntity
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import java.time.ZoneId
import java.util.Locale
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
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
        ruleLabel: String?,
        ruleId: String?,
        contactName: String?
    ) {
        dao.insert(
            BlockedCallEntity(
                timestampMillis = System.currentTimeMillis(),
                number = number?.canonical,
                reason = reason.name,
                mode = mode.name,
                ruleLabel = ruleLabel,
                ruleId = ruleId,
                contactName = contactName
            )
        )
    }

    override fun observeTotalCount(): Flow<Int> = dao.observeTotal()

    override fun observeCountSince(sinceMillis: Long): Flow<Int> = dao.observeSince(sinceMillis)

    override fun observeRecent(limit: Int): Flow<List<BlockedCall>> =
        dao.observeRecent(limit).map { rows -> rows.map { it.toModel() } }

    override fun observeFiltered(filter: BlockedCallFilter, limit: Int): Flow<List<BlockedCall>> {
        val args = FilterArgs.from(filter)
        val rows = if (filter.newestFirst) {
            dao.observeFilteredNewest(args.from, args.noReasons, args.reasons, args.number, args.query, limit)
        } else {
            dao.observeFilteredOldest(args.from, args.noReasons, args.reasons, args.number, args.query, limit)
        }
        return rows.map { list -> list.map { it.toModel() } }
    }

    override fun observeFilteredCount(filter: BlockedCallFilter): Flow<Int> {
        val args = FilterArgs.from(filter)
        return dao.observeFilteredCount(args.from, args.noReasons, args.reasons, args.number, args.query)
    }

    // SQLite treats a negative LIMIT as "no limit".
    override suspend fun getFiltered(filter: BlockedCallFilter): List<BlockedCall> =
        observeFiltered(filter, limit = -1).first()

    override suspend fun delete(id: Long) = dao.deleteById(id)

    override suspend fun clearAll() = dao.clearAll()

    private class FilterArgs(
        val from: Long,
        val noReasons: Int,
        val reasons: List<String>,
        val number: String?,
        val query: String
    ) {
        companion object {
            fun from(filter: BlockedCallFilter): FilterArgs {
                val reasons = filter.reasons.map { it.name }
                return FilterArgs(
                    from = filter.dateRange.sinceMillis(System.currentTimeMillis(), ZoneId.systemDefault()),
                    noReasons = if (reasons.isEmpty()) 1 else 0,
                    reasons = reasons,
                    number = filter.number,
                    query = filter.query.trim().lowercase(Locale.ROOT)
                )
            }
        }
    }

    private fun BlockedCallEntity.toModel() = BlockedCall(
        id = id,
        timestampMillis = timestampMillis,
        number = number,
        reason = DecisionReason.fromName(reason),
        mode = ProtectionMode.fromName(mode),
        ruleLabel = ruleLabel,
        ruleId = ruleId,
        contactName = contactName
    )
}
EOF

w $B/data/export/CsvExporter.kt <<'EOF'
package `in`.hariom.callguard.data.export

import android.content.Context
import android.net.Uri
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.domain.export.BlockedCallCsv
import `in`.hariom.callguard.domain.model.BlockedCall
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Writes a CSV to a location the user chose in Android's file picker. No permission needed. */
@Singleton
class CsvExporter @Inject constructor(
    @ApplicationContext private val context: Context
) {

    suspend fun write(uri: Uri, calls: List<BlockedCall>): Boolean = withContext(Dispatchers.IO) {
        try {
            val stream = context.contentResolver.openOutputStream(uri, "wt")
                ?: return@withContext false
            stream.bufferedWriter(Charsets.UTF_8).use { writer ->
                writer.write(BlockedCallCsv.build(calls))
            }
            true
        } catch (error: IOException) {
            false
        } catch (error: SecurityException) {
            false
        }
    }
}
EOF

# ================================================================ UI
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
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.ui.theme.StatusRed

val DecisionReason.displayText: String
    get() = when (this) {
        DecisionReason.BLACKLISTED -> "On your blacklist"
        DecisionReason.UNSAVED_STRICT -> "Not in your contacts (Strict mode)"
        DecisionReason.EMERGENCY_NUMBER -> "Emergency number"
        DecisionReason.UNKNOWN_CALLER_SMART -> "Not in your contacts (Smart rule)"
        DecisionReason.FIREWALL_RULE -> "Firewall rule"
        DecisionReason.FIREWALL_HIDDEN -> "Firewall rule for hidden caller ID"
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

private val ProtectionMode.shortLabel: String
    get() = when (this) {
        ProtectionMode.STRICT -> "Strict"
        ProtectionMode.SMART -> "Smart"
    }

@Composable
fun BlockedCallRow(
    call: BlockedCall,
    modifier: Modifier = Modifier,
    trailing: (@Composable () -> Unit)? = null
) {
    val context = LocalContext.current
    val time = remember(call.timestampMillis) {
        DateUtils.formatDateTime(
            context,
            call.timestampMillis,
            DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_ABBREV_MONTH
        )
    }
    val title = call.contactName ?: call.number ?: "Hidden number"
    val reason = call.ruleLabel?.let { "${call.reason.displayText} ($it)" } ?: call.reason.displayText
    val details = buildString {
        if (call.contactName != null && call.number != null) append("${call.number} · ")
        append(call.mode.shortLabel)
        call.ruleId?.let { append(" · $it") }
    }

    Row(
        modifier = modifier
            .fillMaxWidth()
            .padding(start = 16.dp, top = 12.dp, bottom = 12.dp, end = if (trailing == null) 16.dp else 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Icon(imageVector = Icons.Filled.Block, contentDescription = null, tint = StatusRed)
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, style = MaterialTheme.typography.titleMedium)
            Text(
                text = reason,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            Text(
                text = "$time · $details",
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        trailing?.invoke()
    }
}
EOF

w $B/features/history/HistoryViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.history

import android.net.Uri
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.data.export.CsvExporter
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.model.DateRange
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import javax.inject.Inject
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class HistoryUiState(
    val loaded: Boolean = false,
    val calls: List<BlockedCall> = emptyList(),
    val matchingCount: Int = 0,
    val totalCount: Int = 0,
    val filter: BlockedCallFilter = BlockedCallFilter()
)

data class UnblockResult(val removedFromBlacklist: Boolean, val whitelist: SaveResult)

@OptIn(ExperimentalCoroutinesApi::class)
@HiltViewModel
class HistoryViewModel @Inject constructor(
    private val blockedCalls: BlockedCallRepository,
    private val whitelist: TrustedNumbersRepository,
    private val blacklist: BlockedNumbersRepository,
    private val exporter: CsvExporter
) : ViewModel() {

    private val filter = MutableStateFlow(BlockedCallFilter())

    val uiState: StateFlow<HistoryUiState> = filter.flatMapLatest { current ->
        combine(
            blockedCalls.observeFiltered(current, DISPLAY_LIMIT),
            blockedCalls.observeFilteredCount(current),
            blockedCalls.observeTotalCount()
        ) { calls, matching, total ->
            HistoryUiState(
                loaded = true,
                calls = calls,
                matchingCount = matching,
                totalCount = total,
                filter = current
            )
        }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), HistoryUiState())

    fun setQuery(text: String) = filter.update { it.copy(query = text) }

    fun setDateRange(range: DateRange) = filter.update { it.copy(dateRange = range) }

    fun toggleReason(reason: DecisionReason) = filter.update {
        it.copy(reasons = if (reason in it.reasons) it.reasons - reason else it.reasons + reason)
    }

    fun setNumber(number: String?) = filter.update { it.copy(number = number) }

    fun setNewestFirst(newestFirst: Boolean) = filter.update { it.copy(newestFirst = newestFirst) }

    fun clearFilters() = filter.update { BlockedCallFilter(newestFirst = it.newestFirst) }

    fun delete(id: Long) {
        viewModelScope.launch { blockedCalls.delete(id) }
    }

    fun clearAll() {
        viewModelScope.launch { blockedCalls.clearAll() }
    }

    suspend fun addToWhitelist(number: String): SaveResult = whitelist.add(number, "", false)

    suspend fun addToBlacklist(number: String): SaveResult = blacklist.add(number, "", false)

    /** Takes the number off the blacklist and puts it on the whitelist, so it rings in every mode. */
    suspend fun unblock(number: String): UnblockResult {
        val removed = blacklist.removeNumber(number)
        return UnblockResult(removed, whitelist.add(number, "", false))
    }

    /** Exports everything the current filters match, in the current order. */
    suspend fun export(uri: Uri): Boolean =
        exporter.write(uri, blockedCalls.getFiltered(filter.value))

    private companion object {
        const val DISPLAY_LIMIT = 1_000
    }
}
EOF

w $B/features/history/HistoryScreen.kt <<'EOF'
@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.history

import android.content.Context
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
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
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DateRange
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.ui.components.BlockedCallRow
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import java.time.LocalDate
import kotlinx.coroutines.launch

private val DateRange.label: String
    get() = when (this) {
        DateRange.ALL -> "All time"
        DateRange.TODAY -> "Today"
        DateRange.LAST_7_DAYS -> "7 days"
        DateRange.LAST_30_DAYS -> "30 days"
    }

/** The reasons that can actually appear in the history, with short names for the chips. */
private val FILTER_REASONS: List<Pair<DecisionReason, String>> = listOf(
    DecisionReason.BLACKLISTED to "Blacklist",
    DecisionReason.UNSAVED_STRICT to "Strict mode",
    DecisionReason.UNKNOWN_CALLER_SMART to "Unknown caller",
    DecisionReason.FIREWALL_RULE to "Firewall",
    DecisionReason.FIREWALL_HIDDEN to "Hidden ID"
)

private fun toast(context: Context, text: String) =
    Toast.makeText(context, text, Toast.LENGTH_SHORT).show()

@Composable
fun HistoryScreen(viewModel: HistoryViewModel = hiltViewModel()) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var query by rememberSaveable { mutableStateOf("") }
    var deleting by remember { mutableStateOf<BlockedCall?>(null) }
    var unblocking by remember { mutableStateOf<BlockedCall?>(null) }
    var clearing by remember { mutableStateOf(false) }

    LaunchedEffect(query) { viewModel.setQuery(query) }

    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/csv")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                toast(context, if (viewModel.export(uri)) "History exported" else "Export failed")
            }
        }
    }

    if (!state.loaded) return

    if (state.totalCount == 0) {
        FeatureEmptyScreen(
            title = "Blocked History",
            icon = Icons.Filled.History,
            emptyTitle = "No blocked calls yet",
            emptyDescription = "Calls blocked by HCC CALLGUARD will be listed here with the " +
                "date, reason and rule. History is kept only on this device."
        )
        return
    }

    ScreenScaffold(title = "Blocked History") { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                androidx.compose.foundation.layout.Column(
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    OutlinedTextField(
                        value = query,
                        onValueChange = { query = it },
                        label = { Text("Search number, name or rule") },
                        leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        DateRange.entries.forEach { range ->
                            FilterChip(
                                selected = state.filter.dateRange == range,
                                onClick = { viewModel.setDateRange(range) },
                                label = { Text(range.label) }
                            )
                        }
                    }
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        FILTER_REASONS.forEach { (reason, label) ->
                            FilterChip(
                                selected = reason in state.filter.reasons,
                                onClick = { viewModel.toggleReason(reason) },
                                label = { Text(label) }
                            )
                        }
                    }
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        FilterChip(
                            selected = true,
                            onClick = { viewModel.setNewestFirst(!state.filter.newestFirst) },
                            label = { Text(if (state.filter.newestFirst) "Newest first" else "Oldest first") }
                        )
                        state.filter.number?.let { number ->
                            FilterChip(
                                selected = true,
                                onClick = { viewModel.setNumber(null) },
                                label = { Text("Number: $number") },
                                trailingIcon = {
                                    Icon(Icons.Filled.Close, contentDescription = "Remove number filter")
                                }
                            )
                        }
                    }
                    Text(
                        text = "${state.matchingCount} of ${state.totalCount} blocked calls" +
                            if (state.matchingCount > state.calls.size) {
                                " (showing the ${if (state.filter.newestFirst) "newest" else "oldest"} ${state.calls.size})"
                            } else {
                                ""
                            },
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        TextButton(
                            onClick = {
                                exportLauncher.launch("hcc-callguard-blocked-calls-${LocalDate.now()}.csv")
                            },
                            enabled = state.matchingCount > 0
                        ) { Text("Export CSV") }
                        TextButton(onClick = { clearing = true }) { Text("Clear all history") }
                        if (state.filter.isActive) {
                            TextButton(
                                onClick = {
                                    query = ""
                                    viewModel.clearFilters()
                                }
                            ) { Text("Reset filters") }
                        }
                    }
                }
            }

            if (state.calls.isEmpty()) {
                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        EmptyState(
                            icon = Icons.Filled.Search,
                            title = "No calls match",
                            description = "Nothing in your history matches these filters."
                        )
                    }
                }
            } else {
                items(state.calls, key = { it.id }) { call ->
                    PremiumCard {
                        BlockedCallRow(
                            call = call,
                            trailing = {
                                CallMenu(
                                    call = call,
                                    onWhitelist = {
                                        val number = call.number ?: return@CallMenu
                                        scope.launch {
                                            toast(context, listMessage(viewModel.addToWhitelist(number), "whitelist"))
                                        }
                                    },
                                    onBlacklist = {
                                        val number = call.number ?: return@CallMenu
                                        scope.launch {
                                            toast(context, listMessage(viewModel.addToBlacklist(number), "blacklist"))
                                        }
                                    },
                                    onUnblock = { unblocking = call },
                                    onFilterNumber = { viewModel.setNumber(call.number) },
                                    onDelete = { deleting = call }
                                )
                            }
                        )
                    }
                }
            }
        }
    }

    deleting?.let { call ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Delete this record?") },
            text = { Text("Only this entry is removed from your history.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.delete(call.id)
                        deleting = null
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }

    unblocking?.let { call ->
        val number = call.number
        AlertDialog(
            onDismissRequest = { unblocking = null },
            title = { Text("Unblock ${number ?: "this caller"}?") },
            text = {
                Text(
                    "The number is removed from your blacklist and added to your whitelist, " +
                        "so its calls ring in Strict and Smart mode."
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        unblocking = null
                        if (number != null) {
                            scope.launch {
                                val result = viewModel.unblock(number)
                                toast(
                                    context,
                                    when {
                                        result.whitelist is SaveResult.Saved -> "Unblocked and added to the whitelist"
                                        result.whitelist is SaveResult.Duplicate -> "Unblocked: already on the whitelist"
                                        else -> "This number cannot be unblocked"
                                    }
                                )
                            }
                        }
                    }
                ) { Text("Unblock") }
            },
            dismissButton = { TextButton(onClick = { unblocking = null }) { Text("Cancel") } }
        )
    }

    if (clearing) {
        AlertDialog(
            onDismissRequest = { clearing = false },
            title = { Text("Clear all history?") },
            text = {
                Text("All ${state.totalCount} blocked call records are deleted from this device. This cannot be undone.")
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.clearAll()
                        clearing = false
                    }
                ) { Text("Clear all") }
            },
            dismissButton = { TextButton(onClick = { clearing = false }) { Text("Cancel") } }
        )
    }
}

private fun listMessage(result: SaveResult, listName: String): String = when (result) {
    is SaveResult.Saved -> "Added to the $listName"
    is SaveResult.Duplicate -> "Already on the $listName"
    else -> "This number cannot be added"
}

@Composable
private fun CallMenu(
    call: BlockedCall,
    onWhitelist: () -> Unit,
    onBlacklist: () -> Unit,
    onUnblock: () -> Unit,
    onFilterNumber: () -> Unit,
    onDelete: () -> Unit
) {
    var open by remember { mutableStateOf(false) }
    Box {
        IconButton(onClick = { open = true }) {
            Icon(Icons.Filled.MoreVert, contentDescription = "Actions for this record")
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            if (call.number != null) {
                DropdownMenuItem(
                    text = { Text("Add to whitelist") },
                    onClick = { open = false; onWhitelist() }
                )
                DropdownMenuItem(
                    text = { Text("Add to blacklist") },
                    onClick = { open = false; onBlacklist() }
                )
                DropdownMenuItem(
                    text = { Text("Unblock") },
                    onClick = { open = false; onUnblock() }
                )
                DropdownMenuItem(
                    text = { Text("Show only this number") },
                    onClick = { open = false; onFilterNumber() }
                )
            }
            DropdownMenuItem(
                text = { Text("Delete record") },
                onClick = { open = false; onDelete() }
            )
        }
    }
}
EOF

# ================================================================ TESTS
w $T/domain/export/BlockedCallCsvTest.kt <<'EOF'
package `in`.hariom.callguard.domain.export

import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BlockedCallCsvTest {

    private val utc = ZoneId.of("UTC")

    private fun call(
        number: String? = "+919876543210",
        contact: String? = null,
        label: String? = null,
        ruleId: String? = "blacklist:5"
    ) = BlockedCall(
        id = 1, timestampMillis = 0L, number = number,
        reason = DecisionReason.BLACKLISTED, mode = ProtectionMode.STRICT,
        ruleLabel = label, ruleId = ruleId, contactName = contact
    )

    @Test
    fun emptyHistory_isJustTheHeader() {
        assertEquals(BlockedCallCsv.HEADER + "\r\n", BlockedCallCsv.build(emptyList(), utc))
    }

    @Test
    fun oneRow_hasAllColumnsInOrder() {
        val csv = BlockedCallCsv.build(listOf(call(contact = "Asha", label = "Spam")), utc)
        val row = csv.lines()[1]
        assertEquals(
            "1970-01-01 00:00:00,0,+919876543210,Asha,BLACKLISTED,STRICT,blacklist:5,Spam",
            row
        )
    }

    @Test
    fun hiddenNumber_leavesTheNumberEmpty() {
        val row = BlockedCallCsv.build(listOf(call(number = null)), utc).lines()[1]
        assertTrue(row.startsWith("1970-01-01 00:00:00,0,,"))
    }

    @Test
    fun commasAndQuotes_areQuoted() {
        assertEquals("\"Smith, John\"", BlockedCallCsv.escape("Smith, John"))
        assertEquals("\"He said \"\"hi\"\"\"", BlockedCallCsv.escape("He said \"hi\""))
    }

    @Test
    fun userText_isProtectedAgainstSpreadsheetFormulas() {
        assertEquals("'=SUM(A1)", BlockedCallCsv.escape("=SUM(A1)"))
        assertEquals("'+1+1", BlockedCallCsv.escape("+1+1"))
        assertEquals("'-2", BlockedCallCsv.escape("-2"))
        assertEquals("'@cmd", BlockedCallCsv.escape("@cmd"))
    }

    @Test
    fun generatedValues_areLeftAlone() {
        assertEquals("+919876543210", BlockedCallCsv.escape("+919876543210", generated = true))
    }

    @Test
    fun nullAndEmpty_becomeEmptyFields() {
        assertEquals("", BlockedCallCsv.escape(null))
        assertEquals("", BlockedCallCsv.escape(""))
    }
}
EOF

w $T/domain/model/DateRangeTest.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DateRangeTest {

    private val utc = ZoneId.of("UTC")
    private val noon = 1_700_000_000_000L + 12L * 60 * 60 * 1000
    private val day = 24L * 60 * 60 * 1000

    @Test
    fun all_startsAtTheBeginningOfTime() {
        assertEquals(0L, DateRange.ALL.sinceMillis(noon, utc))
    }

    @Test
    fun today_startsAtMidnightOfTheSameDay() {
        val start = DateRange.TODAY.sinceMillis(noon, utc)
        assertEquals(0L, start % day)
        assertTrue(start <= noon && noon - start < day)
    }

    @Test
    fun lastWeekAndMonth_goBackTheRightNumberOfDays() {
        assertEquals(noon - 7 * day, DateRange.LAST_7_DAYS.sinceMillis(noon, utc))
        assertEquals(noon - 30 * day, DateRange.LAST_30_DAYS.sinceMillis(noon, utc))
    }

    @Test
    fun filterIsActiveOnlyWhenSomethingIsSet() {
        assertEquals(false, BlockedCallFilter().isActive)
        assertEquals(true, BlockedCallFilter(query = "x").isActive)
        assertEquals(true, BlockedCallFilter(dateRange = DateRange.TODAY).isActive)
        assertEquals(true, BlockedCallFilter(reasons = setOf(DecisionReason.BLACKLISTED)).isActive)
        assertEquals(true, BlockedCallFilter(number = "+91").isActive)
        assertEquals(false, BlockedCallFilter(newestFirst = false).isActive)
    }
}
EOF

w $T/domain/engine/DecisionRuleIdTest.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.firewall.CallerIdPresentation
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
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
import org.junit.Assert.assertNull
import org.junit.Test

class DecisionRuleIdTest {

    private class FakeContacts(private val result: ContactLookupResult) : ContactLookupRepository {
        override suspend fun lookup(number: NormalizedNumber.Valid) = result
    }

    private class FakeRules(
        private val blocked: Set<String> = emptySet(),
        private val trusted: Set<String> = emptySet()
    ) : NumberRuleRepository {
        override suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch? =
            if (number.canonical in blocked) NumberMatch(5, "Spammer", false) else null

        override suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch? =
            if (number.canonical in trusted) NumberMatch(8, "Friend", false) else null

        override fun observeTrustedCount(): Flow<Int> = flowOf(0)
    }

    private val caller = "+442071234567"

    private fun decide(
        mode: ProtectionMode,
        contacts: ContactLookupResult = ContactLookupResult.NotSaved,
        rules: FakeRules = FakeRules(),
        smart: SmartRules = SmartRules(),
        firewall: FirewallInput = FirewallInput(homeRegion = "IN"),
        number: NormalizedNumber = PhoneNumberNormalizer.normalize(caller)
    ) = runBlocking {
        CallDecisionEngine(FakeContacts(contacts), rules)
            .decide(true, number, true, mode, smart, firewall)
    }

    private fun firewallRule(type: FirewallRuleType, value: String = "") =
        FirewallRule(7, "Rule seven", type, value, 0, 0, true, 1, 0)

    @Test
    fun strictUnsaved_namesTheStrictRule() {
        assertEquals("strict:unsaved", decide(ProtectionMode.STRICT).ruleId)
    }

    @Test
    fun blacklist_namesTheListEntry() {
        val result = decide(ProtectionMode.STRICT, rules = FakeRules(blocked = setOf(caller)))
        assertEquals("blacklist:5", result.ruleId)
        assertEquals("Spammer", result.ruleLabel)
    }

    @Test
    fun whitelist_namesTheListEntry() {
        val result = decide(ProtectionMode.STRICT, rules = FakeRules(trusted = setOf(caller)))
        assertEquals("whitelist:8", result.ruleId)
    }

    @Test
    fun smartUnknownCallers_namesTheSmartRule() {
        val result = decide(ProtectionMode.SMART, smart = SmartRules(blockUnknownCallers = true))
        assertEquals("smart:unknown", result.ruleId)
    }

    @Test
    fun firewallNumberRule_namesTheFirewallRule() {
        val result = decide(
            ProtectionMode.SMART,
            firewall = FirewallInput(
                rules = listOf(firewallRule(FirewallRuleType.COUNTRY_CODE, "44")),
                homeRegion = "IN"
            )
        )
        assertEquals("firewall:7", result.ruleId)
        assertEquals("Rule seven", result.ruleLabel)
    }

    @Test
    fun firewallCallerIdRule_namesTheFirewallRule() {
        val result = decide(
            ProtectionMode.SMART,
            number = NormalizedNumber.Hidden,
            firewall = FirewallInput(
                rules = listOf(firewallRule(FirewallRuleType.HIDDEN_PRIVATE)),
                homeRegion = "IN",
                presentation = CallerIdPresentation.RESTRICTED
            )
        )
        assertEquals("firewall:7", result.ruleId)
    }

    @Test
    fun decisionsWithoutARule_haveNoRuleId() {
        assertNull(decide(ProtectionMode.SMART).ruleId)
    }
}
EOF

echo
echo "Phase 6 files created. Next: commit, push and watch the build."
