#!/usr/bin/env bash
# HCC CALLGUARD - Phase 5 generator (Advanced Call Firewall).
# Run from the repo root (~/hcc-callguard) after the Phase 4 build has passed.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/features/lists" ]; then
  echo "ERROR: Phase 4 files not found. Run this inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/domain/firewall" ]; then
  echo "ERROR: Phase 5 already applied. Not overwriting."; exit 1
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

# ================================================================ GRADLE: libphonenumber
grep -q "^libphonenumber = " gradle/libs.versions.toml || {
  sed -i '/^junit = "4.13.2"$/a libphonenumber = "8.13.40"' gradle/libs.versions.toml
  sed -i '/^junit = { group = "junit"/a libphonenumber = { group = "com.googlecode.libphonenumber", name = "libphonenumber", version.ref = "libphonenumber" }' gradle/libs.versions.toml
}
grep -q "libs.libphonenumber" app/build.gradle.kts || \
  sed -i '/implementation(libs.androidx.work.runtime.ktx)/a\    implementation(libs.libphonenumber)' app/build.gradle.kts
sed -i 's/?.toIntOrNull() ?: 6$/?.toIntOrNull() ?: 7/; s/?: "0.6.0"$/?: "0.7.0"/' app/build.gradle.kts

# ================================================================ EDITS TO EXISTING FILES
# ---- Room: schema v4
rep $B/database/CallGuardDatabase.kt <<'EOF'
import `in`.hariom.callguard.database.dao.ProfileDao
@@@@
import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.dao.ProfileDao
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
        ProtectionProfileEntity::class
    ],
    version = 3,
@@@@
        ProtectionProfileEntity::class,
        FirewallRuleEntity::class
    ],
    version = 4,
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
    abstract fun profileDao(): ProfileDao
@@@@
    abstract fun profileDao(): ProfileDao
    abstract fun firewallRuleDao(): FirewallRuleDao
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
import `in`.hariom.callguard.database.dao.ProfileDao
@@@@
import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.dao.ProfileDao
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
            .addMigrations(CallGuardMigrations.MIGRATION_1_2, CallGuardMigrations.MIGRATION_2_3)
@@@@
            .addMigrations(
                CallGuardMigrations.MIGRATION_1_2,
                CallGuardMigrations.MIGRATION_2_3,
                CallGuardMigrations.MIGRATION_3_4
            )
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
    fun provideProfileDao(database: CallGuardDatabase): ProfileDao = database.profileDao()
@@@@
    fun provideProfileDao(database: CallGuardDatabase): ProfileDao = database.profileDao()

    @Provides
    fun provideFirewallRuleDao(database: CallGuardDatabase): FirewallRuleDao =
        database.firewallRuleDao()
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.ProfileRepository
@@@@
import `in`.hariom.callguard.data.firewall.FirewallRuleRepositoryImpl
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import `in`.hariom.callguard.domain.repository.ProfileRepository
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    abstract fun bindProfileRepository(impl: ProfileRepositoryImpl): ProfileRepository
@@@@
    abstract fun bindProfileRepository(impl: ProfileRepositoryImpl): ProfileRepository

    @Binds
    @Singleton
    abstract fun bindFirewallRuleRepository(
        impl: FirewallRuleRepositoryImpl
    ): FirewallRuleRepository
EOF

# ---- Service: build the firewall input for each call
rep $B/service/HccCallScreeningService.kt <<'EOF'
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
@@@@
import `in`.hariom.callguard.data.region.HomeRegionProvider
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
import `in`.hariom.callguard.domain.firewall.CallerIdPresentation
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.firewall.RepeatedCallTracker
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
    @Inject lateinit var notifier: ProtectionNotifier
@@@@
    @Inject lateinit var notifier: ProtectionNotifier
    @Inject lateinit var firewallRules: FirewallRuleRepository
    @Inject lateinit var homeRegions: HomeRegionProvider
    @Inject lateinit var repeatedCalls: RepeatedCallTracker
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
                    mode = current.mode,
                    rules = current.rules
                )
@@@@
                    mode = current.mode,
                    rules = current.rules,
                    firewall = buildFirewallInput(current.enabled, number, details)
                )
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
    private fun extractNumber(details: Call.Details): NormalizedNumber {
@@@@
    /**
     * Only loads firewall data when protection is ON and rules exist. Repeated-caller counts
     * are kept in memory only, and only while a repeated-caller rule is enabled.
     */
    private suspend fun buildFirewallInput(
        enabled: Boolean,
        number: NormalizedNumber,
        details: Call.Details
    ): FirewallInput {
        if (!enabled || details.callDirection != Call.Details.DIRECTION_INCOMING) {
            return FirewallInput()
        }
        val rules = firewallRules.enabledRules()
        if (rules.isEmpty()) return FirewallInput()

        val now = System.currentTimeMillis()
        val callTimes = if (
            number is NormalizedNumber.Valid &&
            rules.any { it.type == FirewallRuleType.REPEATED_CALLER }
        ) {
            repeatedCalls.record(number.canonical, now)
        } else {
            emptyList()
        }
        return FirewallInput(
            rules = rules,
            homeRegion = homeRegions.region(),
            presentation = presentationOf(details),
            callTimesMillis = callTimes,
            nowMillis = now
        )
    }

    private fun presentationOf(details: Call.Details): CallerIdPresentation =
        when (details.handlePresentation) {
            TelecomManager.PRESENTATION_RESTRICTED -> CallerIdPresentation.RESTRICTED
            TelecomManager.PRESENTATION_UNKNOWN -> CallerIdPresentation.UNKNOWN
            TelecomManager.PRESENTATION_PAYPHONE -> CallerIdPresentation.PAYPHONE
            else -> CallerIdPresentation.ALLOWED
        }

    private fun extractNumber(details: Call.Details): NormalizedNumber {
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
DecisionReason.UNKNOWN_CALLER_SMART -> {
@@@@
DecisionReason.UNKNOWN_CALLER_SMART,
                DecisionReason.FIREWALL_RULE -> {
EOF

rep $B/ui/components/BlockedCallRow.kt <<'EOF'
        DecisionReason.UNKNOWN_CALLER_SMART -> "Not in your contacts (Smart rule)"
@@@@
        DecisionReason.UNKNOWN_CALLER_SMART -> "Not in your contacts (Smart rule)"
        DecisionReason.FIREWALL_RULE -> "Firewall rule"
        DecisionReason.FIREWALL_HIDDEN -> "Firewall rule for hidden caller ID"
EOF

rep README.md <<'EOF'
Hidden or invalid numbers are always allowed for now (firewall rules arrive in Phase 5).
Automation, analytics and backup screens show empty states until their phases are built.
@@@@
**Phase 5: advanced firewall.** Prefix, country calling code, international, custom
pattern, repeated-caller and hidden caller ID rules, each with its own switch and priority,
a "test a number" tool and a preview against your saved contacts. Number parsing uses
libphonenumber. A firewall rule never blocks a saved contact, whitelisted or emergency
number. A country calling code comes from the number's prefix and does not prove where the
caller really is. Hidden-ID rules only work if the carrier reports the caller ID type.
Automation, analytics and backup screens show empty states until their phases are built.
EOF

rep CHANGELOG.md <<'EOF'
## [0.6.0] - Phase 4
@@@@
## [0.7.0] - Phase 5

### Added
- Firewall rules: prefix, country calling code, international, custom pattern
  (digits, X wildcard, trailing *), repeated caller, private caller ID, unavailable caller ID.
- Per-rule enable switch, priority (move up or down), edit and delete.
- "Test a number" tool and a preview that counts how many saved contacts a rule matches.
- libphonenumber for international number parsing; home country taken from the SIM or locale.
- Rules never block saved contacts, whitelisted or emergency numbers. Without Contacts
  access, number rules cannot run (calls are allowed) and the Firewall screen says so.
- Repeated-caller counts live in memory only and only while such a rule is enabled.
- Room schema v4 (firewall_rules) with a real migration.
- Unit tests for every rule type, the validator, the tracker and the engine integration.

### Notes
- Strict mode only uses the caller-ID rules; it already blocks every unsaved number.
- Country codes come from the number prefix and do not prove where a caller is.

## [0.6.0] - Phase 4
EOF

# ================================================================ DOMAIN: firewall
w $B/domain/firewall/FirewallRule.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

enum class FirewallRuleType {
    PREFIX,
    COUNTRY_CODE,
    INTERNATIONAL,
    PATTERN,
    REPEATED_CALLER,
    HIDDEN_PRIVATE,
    HIDDEN_UNAVAILABLE;

    companion object {
        fun fromName(name: String?): FirewallRuleType =
            entries.firstOrNull { it.name == name } ?: PREFIX
    }
}

/** What Android reports about the caller ID. Many carriers do not report it reliably. */
enum class CallerIdPresentation {
    ALLOWED,
    RESTRICTED,
    UNKNOWN,
    PAYPHONE
}

data class FirewallRule(
    val id: Long,
    val name: String,
    val type: FirewallRuleType,
    val value: String,
    val threshold: Int,
    val windowMinutes: Int,
    val enabled: Boolean,
    val priority: Int,
    val createdAtMillis: Long
)

/** What the user typed in the rule editor, before it is saved. */
data class FirewallDraft(
    val name: String,
    val type: FirewallRuleType,
    val value: String,
    val threshold: Int,
    val windowMinutes: Int
)

/** Everything the engine needs from the firewall for one call. */
data class FirewallInput(
    val rules: List<FirewallRule> = emptyList(),
    val homeRegion: String? = null,
    val presentation: CallerIdPresentation = CallerIdPresentation.ALLOWED,
    val callTimesMillis: List<Long> = emptyList(),
    val nowMillis: Long = 0L
)
EOF

w $B/domain/firewall/NumberInfoParser.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

import com.google.i18n.phonenumbers.NumberParseException
import com.google.i18n.phonenumbers.PhoneNumberUtil
import `in`.hariom.callguard.domain.model.NormalizedNumber

/** [callingCode] and [nationalNumber] are null when the number cannot be parsed reliably. */
data class NumberInfo(val callingCode: Int?, val nationalNumber: String?)

object NumberInfoParser {

    private val util: PhoneNumberUtil by lazy { PhoneNumberUtil.getInstance() }

    /**
     * International numbers are parsed as they are. A number without a plus is read as a
     * number of [homeRegion]; without a home region it cannot be placed and is left unparsed.
     */
    fun parse(number: NormalizedNumber.Valid, homeRegion: String?): NumberInfo = try {
        val parsed = if (number.hasPlus) {
            util.parse("+${number.digits}", null)
        } else {
            util.parse(number.digits, homeRegion)
        }
        NumberInfo(parsed.countryCode, util.getNationalSignificantNumber(parsed))
    } catch (error: NumberParseException) {
        NumberInfo(null, null)
    }

    fun callingCodeForRegion(region: String?): Int? {
        if (region.isNullOrBlank()) return null
        val code = util.getCountryCodeForRegion(region)
        return code.takeIf { it > 0 }
    }

    fun isKnownCallingCode(code: Int): Boolean =
        util.getRegionCodeForCountryCode(code) != PhoneNumberUtil.UNKNOWN_REGION
}
EOF

w $B/domain/firewall/FirewallMatcher.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

import `in`.hariom.callguard.domain.model.NormalizedNumber

/**
 * Exact, rule-by-rule matching. Nothing here is fuzzy: a prefix or pattern must match the
 * number's digits as written, and a plus-less prefix or pattern only applies to numbers of
 * the user's own country, so it cannot catch another country's numbers by accident.
 */
object FirewallMatcher {

    /** The enabled number rule with the lowest priority value that matches, or null. */
    fun firstMatch(number: NormalizedNumber.Valid, input: FirewallInput): FirewallRule? {
        val candidates = input.rules
            .filter { it.enabled && it.type.isNumberRule() }
            .sortedBy { it.priority }
        if (candidates.isEmpty()) return null
        val info = NumberInfoParser.parse(number, input.homeRegion)
        return candidates.firstOrNull { matches(it, number, info, input) }
    }

    fun matches(rule: FirewallRule, number: NormalizedNumber.Valid, input: FirewallInput): Boolean =
        matches(rule, number, NumberInfoParser.parse(number, input.homeRegion), input)

    private fun matches(
        rule: FirewallRule,
        number: NormalizedNumber.Valid,
        info: NumberInfo,
        input: FirewallInput
    ): Boolean {
        val homeCode = NumberInfoParser.callingCodeForRegion(input.homeRegion)
        return when (rule.type) {
            FirewallRuleType.PREFIX -> matchesPrefix(rule.value, number, info, homeCode)
            FirewallRuleType.COUNTRY_CODE -> {
                val wanted = parseCode(rule.value)
                wanted != null && info.callingCode == wanted
            }
            FirewallRuleType.INTERNATIONAL -> {
                val home = parseCode(rule.value) ?: homeCode
                val code = info.callingCode
                home != null && code != null && code != home
            }
            FirewallRuleType.PATTERN -> matchesPattern(rule.value, number, info, homeCode)
            FirewallRuleType.REPEATED_CALLER -> {
                val windowMillis = rule.windowMinutes * 60_000L
                rule.threshold > 0 && input.callTimesMillis.count {
                    input.nowMillis - it <= windowMillis
                } >= rule.threshold
            }
            FirewallRuleType.HIDDEN_PRIVATE,
            FirewallRuleType.HIDDEN_UNAVAILABLE -> false
        }
    }

    private fun matchesPrefix(
        rawPrefix: String,
        number: NormalizedNumber.Valid,
        info: NumberInfo,
        homeCode: Int?
    ): Boolean {
        val prefix = rawPrefix.filter { it == '+' || it in '0'..'9' }
        if (prefix.isEmpty() || prefix == "+") return false
        return if (prefix.startsWith("+")) {
            val e164 = internationalDigits(number, info) ?: return false
            e164.startsWith(prefix.substring(1))
        } else {
            val local = domesticDigits(info, homeCode) ?: return false
            local.startsWith(prefix)
        }
    }

    private fun matchesPattern(
        rawPattern: String,
        number: NormalizedNumber.Valid,
        info: NumberInfo,
        homeCode: Int?
    ): Boolean {
        val pattern = rawPattern.trim()
        if (pattern.isEmpty()) return false
        val target = if (pattern.startsWith("+")) {
            internationalDigits(number, info)
        } else {
            domesticDigits(info, homeCode)
        } ?: return false
        return PatternMatcher.matches(pattern.trimStart('+'), target)
    }

    /** Country code plus national number, without the plus. */
    private fun internationalDigits(number: NormalizedNumber.Valid, info: NumberInfo): String? {
        val code = info.callingCode
        val national = info.nationalNumber
        return when {
            code != null && national != null -> "$code$national"
            number.hasPlus -> number.digits
            else -> null
        }
    }

    /** National number, only for numbers of the user's own country. */
    private fun domesticDigits(info: NumberInfo, homeCode: Int?): String? =
        if (homeCode != null && info.callingCode == homeCode) info.nationalNumber else null

    private fun parseCode(value: String): Int? = value.trim().trimStart('+').toIntOrNull()

    private fun FirewallRuleType.isNumberRule(): Boolean =
        this != FirewallRuleType.HIDDEN_PRIVATE && this != FirewallRuleType.HIDDEN_UNAVAILABLE
}
EOF

w $B/domain/firewall/PatternMatcher.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

/**
 * Simple number patterns, deliberately not regular expressions:
 * digits match themselves, X matches any one digit, and a trailing * matches any digits.
 */
object PatternMatcher {

    private val VALID = Regex("^\\+?[0-9Xx]{1,15}\\*?$")
    private const val MIN_FIXED_DIGITS = 3

    fun validate(pattern: String): String? {
        val text = pattern.trim()
        if (!VALID.matches(text)) {
            return "Use digits, X for any digit, and * only at the end. Example: +1900* or 98XXXXX210."
        }
        val fixedDigits = text.count { it in '0'..'9' }
        if (fixedDigits < MIN_FIXED_DIGITS) {
            return "A pattern needs at least $MIN_FIXED_DIGITS fixed digits so it cannot match everything."
        }
        return null
    }

    /** [pattern] has no leading plus. [target] is digits only. */
    fun matches(pattern: String, target: String): Boolean {
        val text = pattern.uppercase()
        val open = text.endsWith("*")
        val stem = if (open) text.dropLast(1) else text
        if (open) {
            if (target.length < stem.length) return false
        } else if (target.length != stem.length) {
            return false
        }
        return stem.indices.all { index -> stem[index] == 'X' || stem[index] == target[index] }
    }
}
EOF

w $B/domain/firewall/FirewallRuleValidator.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

object FirewallRuleValidator {

    const val MIN_THRESHOLD = 2
    const val MAX_THRESHOLD = 20
    const val MIN_WINDOW_MINUTES = 1
    const val MAX_WINDOW_MINUTES = 60

    /** Returns a message for the user, or null when the rule is acceptable. */
    fun validate(draft: FirewallDraft): String? = when (draft.type) {
        FirewallRuleType.PREFIX -> validatePrefix(draft.value)
        FirewallRuleType.COUNTRY_CODE -> validateCountryCode(draft.value, allowBlank = false)
        FirewallRuleType.INTERNATIONAL -> validateCountryCode(draft.value, allowBlank = true)
        FirewallRuleType.PATTERN -> PatternMatcher.validate(draft.value)
        FirewallRuleType.REPEATED_CALLER -> when {
            draft.threshold !in MIN_THRESHOLD..MAX_THRESHOLD ->
                "Calls must be between $MIN_THRESHOLD and $MAX_THRESHOLD."
            draft.windowMinutes !in MIN_WINDOW_MINUTES..MAX_WINDOW_MINUTES ->
                "Minutes must be between $MIN_WINDOW_MINUTES and $MAX_WINDOW_MINUTES."
            else -> null
        }
        FirewallRuleType.HIDDEN_PRIVATE,
        FirewallRuleType.HIDDEN_UNAVAILABLE -> null
    }

    private fun validatePrefix(value: String): String? {
        val prefix = value.filter { it == '+' || it in '0'..'9' }
        val digits = prefix.filter { it in '0'..'9' }
        return when {
            prefix.isEmpty() -> "Enter a prefix, for example +91140 or 140."
            prefix.count { it == '+' } > 1 || (prefix.contains('+') && !prefix.startsWith("+")) ->
                "Use + only at the start."
            digits.isEmpty() || digits.length > 15 -> "A prefix has 1 to 15 digits."
            !prefix.startsWith("+") && digits.length < 2 ->
                "A prefix without + needs at least 2 digits."
            else -> null
        }
    }

    private fun validateCountryCode(value: String, allowBlank: Boolean): String? {
        if (value.isBlank()) {
            return if (allowBlank) null else "Enter a country calling code, for example 1 or 44."
        }
        val code = value.trim().trimStart('+').toIntOrNull()
        return if (code == null || !NumberInfoParser.isKnownCallingCode(code)) {
            "Enter a valid country calling code, for example 1 or 44."
        } else {
            null
        }
    }
}
EOF

w $B/domain/firewall/FirewallDescriber.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

object FirewallDescriber {

    fun defaultName(draft: FirewallDraft): String = when (draft.type) {
        FirewallRuleType.PREFIX -> "Prefix ${draft.value.trim()}"
        FirewallRuleType.COUNTRY_CODE -> "Country code +${draft.value.trim().trimStart('+')}"
        FirewallRuleType.INTERNATIONAL -> "International calls"
        FirewallRuleType.PATTERN -> "Pattern ${draft.value.trim()}"
        FirewallRuleType.REPEATED_CALLER ->
            "${draft.threshold} calls in ${draft.windowMinutes} min"
        FirewallRuleType.HIDDEN_PRIVATE -> "Private caller ID"
        FirewallRuleType.HIDDEN_UNAVAILABLE -> "Unavailable caller ID"
    }

    fun describe(rule: FirewallRule): String = when (rule.type) {
        FirewallRuleType.PREFIX ->
            if (rule.value.trim().startsWith("+")) {
                "Numbers that start with ${rule.value.trim()}"
            } else {
                "Numbers from your country that start with ${rule.value.trim()}"
            }
        FirewallRuleType.COUNTRY_CODE ->
            "Numbers with country calling code +${rule.value.trim().trimStart('+')}"
        FirewallRuleType.INTERNATIONAL ->
            if (rule.value.isBlank()) {
                "Numbers with a different country calling code than your own"
            } else {
                "Numbers with a country calling code other than +${rule.value.trim().trimStart('+')}"
            }
        FirewallRuleType.PATTERN -> "Numbers matching ${rule.value.trim()}"
        FirewallRuleType.REPEATED_CALLER ->
            "A number that calls ${rule.threshold} times within ${rule.windowMinutes} minutes"
        FirewallRuleType.HIDDEN_PRIVATE -> "Calls whose caller ID is marked private"
        FirewallRuleType.HIDDEN_UNAVAILABLE -> "Calls with no caller ID available"
    }
}
EOF

w $B/domain/firewall/RepeatedCallTracker.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

import javax.inject.Inject
import javax.inject.Singleton

/**
 * Remembers recent call times per number, in memory only. Nothing is written to disk, it is
 * lost when the app process ends, and the service only feeds it while a repeated-caller
 * rule is enabled.
 */
@Singleton
class RepeatedCallTracker @Inject constructor() {

    private val lock = Any()
    private val calls = HashMap<String, ArrayDeque<Long>>()

    /** Records a call and returns this number's recent call times, oldest first. */
    fun record(key: String, nowMillis: Long): List<Long> = synchronized(lock) {
        prune(nowMillis)
        val times = calls.getOrPut(key) { ArrayDeque() }
        times.addLast(nowMillis)
        while (times.size > MAX_TIMES_PER_NUMBER) times.removeFirst()
        if (calls.size > MAX_NUMBERS) {
            calls.entries.minByOrNull { it.value.last() }?.let { calls.remove(it.key) }
        }
        times.toList()
    }

    private fun prune(nowMillis: Long) {
        val iterator = calls.entries.iterator()
        while (iterator.hasNext()) {
            val times = iterator.next().value
            while (times.isNotEmpty() && nowMillis - times.first() > RETENTION_MILLIS) {
                times.removeFirst()
            }
            if (times.isEmpty()) iterator.remove()
        }
    }

    private companion object {
        const val RETENTION_MILLIS = 60 * 60_000L
        const val MAX_TIMES_PER_NUMBER = 50
        const val MAX_NUMBERS = 200
    }
}
EOF

w $B/domain/repository/FirewallRuleRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallRule
import kotlinx.coroutines.flow.Flow

interface FirewallRuleRepository {
    fun observeAll(): Flow<List<FirewallRule>>

    /** Enabled rules in priority order. Used by the call screening service. */
    suspend fun enabledRules(): List<FirewallRule>

    suspend fun add(draft: FirewallDraft): Long
    suspend fun update(id: Long, draft: FirewallDraft)
    suspend fun setEnabled(id: Long, enabled: Boolean)
    suspend fun delete(id: Long)

    /** Swaps the rule's priority with its neighbour. */
    suspend fun move(id: Long, up: Boolean)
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

/** [ruleLabel] names the list entry or firewall rule that caused the decision, if any. */
data class CallDecision(
    val action: CallAction,
    val reason: DecisionReason,
    val ruleLabel: String? = null
)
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
 * lookup never blocks: protection pauses instead.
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
            return allow(DecisionReason.EMERGENCY_NUMBER, trusted.label)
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
            block(DecisionReason.FIREWALL_HIDDEN, rule.name)
        } else {
            allow(DecisionReason.HIDDEN_NUMBER)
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
        rules: SmartRules,
        firewall: FirewallInput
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

        val firewallRule = FirewallMatcher.firstMatch(number, firewall)
        if (firewallRule != null) {
            return decideByContacts(
                number = number,
                unsavedReason = DecisionReason.FIREWALL_RULE,
                unsavedLabel = firewallRule.name
            )
        }

        if (rules.blockUnknownCallers) {
            return decideByContacts(number, DecisionReason.UNKNOWN_CALLER_SMART)
        }
        return allow(DecisionReason.SMART_NO_RULE_MATCHED)
    }

    private suspend fun decideByContacts(
        number: NormalizedNumber.Valid,
        unsavedReason: DecisionReason,
        unsavedLabel: String? = null
    ): CallDecision = when (contacts.lookup(number)) {
        is ContactLookupResult.Saved -> allow(DecisionReason.SAVED_CONTACT)
        ContactLookupResult.NotSaved -> block(unsavedReason, unsavedLabel)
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
w $B/database/entity/FirewallRuleEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "firewall_rules")
data class FirewallRuleEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "name")
    val name: String,
    @ColumnInfo(name = "type")
    val type: String,
    @ColumnInfo(name = "rule_value")
    val ruleValue: String,
    @ColumnInfo(name = "threshold")
    val threshold: Int,
    @ColumnInfo(name = "window_minutes")
    val windowMinutes: Int,
    @ColumnInfo(name = "enabled")
    val enabled: Boolean,
    @ColumnInfo(name = "priority")
    val priority: Int,
    @ColumnInfo(name = "created_at")
    val createdAtMillis: Long
)
EOF

w $B/database/dao/FirewallRuleDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Transaction
import androidx.room.Update
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
import kotlinx.coroutines.flow.Flow

@Dao
abstract class FirewallRuleDao {
    @Insert
    abstract suspend fun insert(entity: FirewallRuleEntity): Long

    @Update
    abstract suspend fun update(entity: FirewallRuleEntity)

    @Query("DELETE FROM firewall_rules WHERE id = :id")
    abstract suspend fun deleteById(id: Long)

    @Query("SELECT * FROM firewall_rules WHERE id = :id")
    abstract suspend fun findById(id: Long): FirewallRuleEntity?

    @Query("SELECT * FROM firewall_rules ORDER BY priority ASC, id ASC")
    abstract fun observeAll(): Flow<List<FirewallRuleEntity>>

    @Query("SELECT * FROM firewall_rules WHERE enabled = 1 ORDER BY priority ASC, id ASC")
    abstract suspend fun enabledRules(): List<FirewallRuleEntity>

    @Query("SELECT COALESCE(MAX(priority), 0) FROM firewall_rules")
    abstract suspend fun maxPriority(): Int

    @Query("UPDATE firewall_rules SET enabled = :enabled WHERE id = :id")
    abstract suspend fun setEnabled(id: Long, enabled: Boolean)

    @Query("UPDATE firewall_rules SET priority = :priority WHERE id = :id")
    abstract suspend fun setPriority(id: Long, priority: Int)

    @Transaction
    open suspend fun swapPriorities(first: FirewallRuleEntity, second: FirewallRuleEntity) {
        setPriority(first.id, second.priority)
        setPriority(second.id, first.priority)
    }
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

    /** v3 -> v4: adds the firewall rules table. Existing data is untouched. */
    val MIGRATION_3_4: Migration = object : Migration(3, 4) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `firewall_rules` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`name` TEXT NOT NULL, " +
                    "`type` TEXT NOT NULL, " +
                    "`rule_value` TEXT NOT NULL, " +
                    "`threshold` INTEGER NOT NULL, " +
                    "`window_minutes` INTEGER NOT NULL, " +
                    "`enabled` INTEGER NOT NULL, " +
                    "`priority` INTEGER NOT NULL, " +
                    "`created_at` INTEGER NOT NULL)"
            )
        }
    }
}
EOF

# ================================================================ DATA
w $B/data/firewall/FirewallRuleRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.firewall

import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
import `in`.hariom.callguard.domain.firewall.FirewallDescriber
import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

@Singleton
class FirewallRuleRepositoryImpl @Inject constructor(
    private val dao: FirewallRuleDao
) : FirewallRuleRepository {

    override fun observeAll(): Flow<List<FirewallRule>> =
        dao.observeAll().map { rows -> rows.map { it.toRule() } }

    override suspend fun enabledRules(): List<FirewallRule> =
        dao.enabledRules().map { it.toRule() }

    override suspend fun add(draft: FirewallDraft): Long = dao.insert(
        FirewallRuleEntity(
            name = draft.name.trim().ifBlank { FirewallDescriber.defaultName(draft) },
            type = draft.type.name,
            ruleValue = draft.value.trim(),
            threshold = draft.threshold,
            windowMinutes = draft.windowMinutes,
            enabled = true,
            priority = dao.maxPriority() + 1,
            createdAtMillis = System.currentTimeMillis()
        )
    )

    override suspend fun update(id: Long, draft: FirewallDraft) {
        val current = dao.findById(id) ?: return
        dao.update(
            current.copy(
                name = draft.name.trim().ifBlank { FirewallDescriber.defaultName(draft) },
                type = draft.type.name,
                ruleValue = draft.value.trim(),
                threshold = draft.threshold,
                windowMinutes = draft.windowMinutes
            )
        )
    }

    override suspend fun setEnabled(id: Long, enabled: Boolean) = dao.setEnabled(id, enabled)

    override suspend fun delete(id: Long) = dao.deleteById(id)

    override suspend fun move(id: Long, up: Boolean) {
        val ordered = dao.observeAll().first()
        val index = ordered.indexOfFirst { it.id == id }
        val neighbourIndex = if (up) index - 1 else index + 1
        if (index < 0 || neighbourIndex !in ordered.indices) return
        dao.swapPriorities(ordered[index], ordered[neighbourIndex])
    }

    private fun FirewallRuleEntity.toRule() = FirewallRule(
        id = id,
        name = name,
        type = FirewallRuleType.fromName(type),
        value = ruleValue,
        threshold = threshold,
        windowMinutes = windowMinutes,
        enabled = enabled,
        priority = priority,
        createdAtMillis = createdAtMillis
    )
}
EOF

w $B/data/region/HomeRegionProvider.kt <<'EOF'
package `in`.hariom.callguard.data.region

import android.content.Context
import android.telephony.TelephonyManager
import dagger.hilt.android.qualifiers.ApplicationContext
import java.util.Locale
import javax.inject.Inject
import javax.inject.Singleton

/**
 * The user's home country as a two-letter region such as "IN". Taken from the SIM, then the
 * mobile network, then the phone's language settings. None of these needs a permission.
 */
@Singleton
class HomeRegionProvider @Inject constructor(
    @ApplicationContext private val context: Context
) {

    fun region(): String? {
        val telephony = context.getSystemService(TelephonyManager::class.java)
        val candidates = listOf(
            telephony?.simCountryIso,
            telephony?.networkCountryIso,
            Locale.getDefault().country
        )
        return candidates
            .firstOrNull { !it.isNullOrBlank() && it.length == 2 }
            ?.uppercase(Locale.ROOT)
    }
}
EOF

w $B/data/contacts/ContactNumberReader.kt <<'EOF'
package `in`.hariom.callguard.data.contacts

import android.content.Context
import android.provider.ContactsContract
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.permissions.PermissionChecker
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Reads saved numbers on the device so a rule's impact can be counted. The numbers are used
 * in memory for that one count and are never stored or sent anywhere.
 */
@Singleton
class ContactNumberReader @Inject constructor(
    @ApplicationContext private val context: Context,
    private val permissions: PermissionChecker
) {

    /** Null when Contacts access is missing. */
    suspend fun readNumbers(limit: Int = 5_000): List<String>? = withContext(Dispatchers.IO) {
        if (!permissions.isContactsGranted()) return@withContext null
        try {
            val numbers = ArrayList<String>()
            context.contentResolver.query(
                ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                arrayOf(ContactsContract.CommonDataKinds.Phone.NUMBER),
                null,
                null,
                null
            )?.use { cursor ->
                while (cursor.moveToNext() && numbers.size < limit) {
                    cursor.getString(0)?.let { numbers.add(it) }
                }
            }
            numbers
        } catch (error: SecurityException) {
            null
        }
    }
}
EOF

# ================================================================ FEATURE: FIREWALL SCREEN
w $B/features/firewall/FirewallViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.firewall

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.data.contacts.ContactNumberReader
import `in`.hariom.callguard.data.region.HomeRegionProvider
import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallMatcher
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.firewall.FirewallRuleValidator
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

sealed interface RuleSaveResult {
    data object Saved : RuleSaveResult
    data class Invalid(val message: String) : RuleSaveResult
}

sealed interface ContactImpact {
    data object NeedsPermission : ContactImpact
    data object NotApplicable : ContactImpact
    data class Counts(val matching: Int, val total: Int) : ContactImpact
}

@HiltViewModel
class FirewallViewModel @Inject constructor(
    private val repository: FirewallRuleRepository,
    private val contactNumbers: ContactNumberReader,
    private val homeRegions: HomeRegionProvider
) : ViewModel() {

    val rules: StateFlow<List<FirewallRule>> = repository.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    fun homeRegion(): String? = homeRegions.region()

    suspend fun save(id: Long?, draft: FirewallDraft): RuleSaveResult {
        val problem = FirewallRuleValidator.validate(draft)
        if (problem != null) return RuleSaveResult.Invalid(problem)
        if (id == null) repository.add(draft) else repository.update(id, draft)
        return RuleSaveResult.Saved
    }

    fun setEnabled(id: Long, enabled: Boolean) {
        viewModelScope.launch { repository.setEnabled(id, enabled) }
    }

    fun delete(id: Long) {
        viewModelScope.launch { repository.delete(id) }
    }

    fun move(id: Long, up: Boolean) {
        viewModelScope.launch { repository.move(id, up) }
    }

    /** Counts how many saved contacts a draft rule matches. They would still be allowed. */
    suspend fun previewContacts(draft: FirewallDraft): ContactImpact {
        if (draft.type == FirewallRuleType.REPEATED_CALLER ||
            draft.type == FirewallRuleType.HIDDEN_PRIVATE ||
            draft.type == FirewallRuleType.HIDDEN_UNAVAILABLE
        ) {
            return ContactImpact.NotApplicable
        }
        if (FirewallRuleValidator.validate(draft) != null) return ContactImpact.NotApplicable
        val raw = contactNumbers.readNumbers() ?: return ContactImpact.NeedsPermission

        return withContext(Dispatchers.Default) {
            val rule = FirewallRule(
                id = 0, name = "", type = draft.type, value = draft.value,
                threshold = draft.threshold, windowMinutes = draft.windowMinutes,
                enabled = true, priority = 0, createdAtMillis = 0
            )
            val input = FirewallInput(homeRegion = homeRegion())
            val valid = raw.mapNotNull { PhoneNumberNormalizer.normalize(it) as? NormalizedNumber.Valid }
            ContactImpact.Counts(
                matching = valid.count { FirewallMatcher.matches(rule, it, input) },
                total = valid.size
            )
        }
    }

    /** Which current rule would catch this number. Caller-ID and repeated rules cannot be tested. */
    fun testNumber(raw: String): String {
        val number = PhoneNumberNormalizer.normalize(raw) as? NormalizedNumber.Valid
            ?: return "Enter a valid phone number."
        val input = FirewallInput(rules = rules.value, homeRegion = homeRegion())
        val match = FirewallMatcher.firstMatch(number, input)
            ?: return "No firewall rule matches this number."
        return "The rule \"${match.name}\" would block this number, unless it is saved in " +
            "your contacts, on your whitelist, or an emergency number."
    }
}
EOF

w $B/features/firewall/FirewallScreen.kt <<'EOF'
@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.firewall

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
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
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Security
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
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
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.firewall.FirewallDescriber
import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.ContactsPermissionStatus
import `in`.hariom.callguard.features.setup.SetupViewModel
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.theme.StatusAmber
import kotlinx.coroutines.launch

private val FirewallRuleType.label: String
    get() = when (this) {
        FirewallRuleType.PREFIX -> "Prefix"
        FirewallRuleType.COUNTRY_CODE -> "Country code"
        FirewallRuleType.INTERNATIONAL -> "International"
        FirewallRuleType.PATTERN -> "Pattern"
        FirewallRuleType.REPEATED_CALLER -> "Repeated caller"
        FirewallRuleType.HIDDEN_PRIVATE -> "Private ID"
        FirewallRuleType.HIDDEN_UNAVAILABLE -> "Unavailable ID"
    }

private fun FirewallRuleType.needsContacts(): Boolean =
    this != FirewallRuleType.HIDDEN_PRIVATE && this != FirewallRuleType.HIDDEN_UNAVAILABLE

@Composable
fun FirewallScreen(
    onBack: () -> Unit,
    viewModel: FirewallViewModel = hiltViewModel(),
    setupViewModel: SetupViewModel = hiltViewModel()
) {
    val rules by viewModel.rules.collectAsStateWithLifecycle()
    val readiness by setupViewModel.readiness.collectAsStateWithLifecycle()
    OnActivityResume { setupViewModel.refresh(false) }

    var adding by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<FirewallRule?>(null) }
    var deleting by remember { mutableStateOf<FirewallRule?>(null) }

    val contactsMissing = readiness.contacts != ContactsPermissionStatus.GRANTED &&
        rules.any { it.enabled && it.type.needsContacts() }

    ScreenScaffold(title = "Firewall", onBack = onBack) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Text(
                    text = "Firewall rules apply in Smart mode, after your emergency numbers, " +
                        "blacklist and whitelist are checked. A rule never blocks a number " +
                        "saved in your contacts. Strict mode only uses the caller ID rules, " +
                        "because it already blocks every unsaved number. A country code comes " +
                        "from the number's prefix and does not prove where a caller really is.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }

            if (contactsMissing) {
                item {
                    PremiumCard(
                        modifier = Modifier.fillMaxWidth(),
                        containerColor = StatusAmber.copy(alpha = 0.15f),
                        borderColor = StatusAmber.copy(alpha = 0.6f)
                    ) {
                        Text(
                            text = "Contacts access is off. Number rules cannot run until you " +
                                "allow it, because saved contacts must never be blocked. " +
                                "Calls are allowed in the meantime.",
                            style = MaterialTheme.typography.bodyMedium,
                            modifier = Modifier.padding(16.dp)
                        )
                    }
                }
            }

            item { NumberTester(onTest = viewModel::testNumber) }

            if (rules.isEmpty()) {
                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        EmptyState(
                            icon = Icons.Filled.Security,
                            title = "No firewall rules",
                            description = "Add a rule to block number prefixes, country codes, " +
                                "international calls, repeated callers or hidden caller IDs."
                        )
                    }
                }
            } else {
                items(rules, key = { it.id }) { rule ->
                    val index = rules.indexOf(rule)
                    RuleCard(
                        rule = rule,
                        canMoveUp = index > 0,
                        canMoveDown = index < rules.lastIndex,
                        onToggle = { viewModel.setEnabled(rule.id, it) },
                        onMoveUp = { viewModel.move(rule.id, up = true) },
                        onMoveDown = { viewModel.move(rule.id, up = false) },
                        onEdit = { editing = rule },
                        onDelete = { deleting = rule }
                    )
                }
            }

            item {
                Button(onClick = { adding = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Add rule")
                }
            }
        }
    }

    if (adding) {
        RuleDialog(
            initial = null,
            homeRegion = viewModel.homeRegion(),
            onSave = { draft -> viewModel.save(null, draft) },
            onPreview = { draft -> viewModel.previewContacts(draft) },
            onDismiss = { adding = false }
        )
    }

    editing?.let { rule ->
        RuleDialog(
            initial = rule,
            homeRegion = viewModel.homeRegion(),
            onSave = { draft -> viewModel.save(rule.id, draft) },
            onPreview = { draft -> viewModel.previewContacts(draft) },
            onDismiss = { editing = null }
        )
    }

    deleting?.let { rule ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Delete rule?") },
            text = { Text("\"${rule.name}\" will be deleted.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.delete(rule.id)
                        deleting = null
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun NumberTester(onTest: (String) -> String) {
    var number by remember { mutableStateOf("") }
    var result by remember { mutableStateOf<String?>(null) }

    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Test a number", style = MaterialTheme.typography.titleMedium)
            OutlinedTextField(
                value = number,
                onValueChange = {
                    number = it
                    result = null
                },
                label = { Text("Phone number") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                modifier = Modifier.fillMaxWidth()
            )
            OutlinedButton(onClick = { result = onTest(number) }) { Text("Check") }
            result?.let { Text(it, style = MaterialTheme.typography.bodyMedium) }
            Text(
                text = "Repeated caller and caller ID rules cannot be tested here.",
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
private fun RuleCard(
    rule: FirewallRule,
    canMoveUp: Boolean,
    canMoveDown: Boolean,
    onToggle: (Boolean) -> Unit,
    onMoveUp: () -> Unit,
    onMoveDown: () -> Unit,
    onEdit: () -> Unit,
    onDelete: () -> Unit
) {
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(start = 16.dp, top = 12.dp, end = 8.dp, bottom = 4.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(rule.name, style = MaterialTheme.typography.titleMedium)
                    Text(
                        text = FirewallDescriber.describe(rule),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Switch(
                    checked = rule.enabled,
                    onCheckedChange = onToggle,
                    modifier = Modifier.padding(end = 8.dp)
                )
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onMoveUp, enabled = canMoveUp) {
                    Icon(Icons.Filled.KeyboardArrowUp, contentDescription = "Move ${rule.name} up")
                }
                IconButton(onClick = onMoveDown, enabled = canMoveDown) {
                    Icon(Icons.Filled.KeyboardArrowDown, contentDescription = "Move ${rule.name} down")
                }
                IconButton(onClick = onEdit) {
                    Icon(Icons.Filled.Edit, contentDescription = "Edit ${rule.name}")
                }
                IconButton(onClick = onDelete) {
                    Icon(Icons.Filled.Delete, contentDescription = "Delete ${rule.name}")
                }
            }
        }
    }
}

@Composable
private fun RuleDialog(
    initial: FirewallRule?,
    homeRegion: String?,
    onSave: suspend (FirewallDraft) -> RuleSaveResult,
    onPreview: suspend (FirewallDraft) -> ContactImpact,
    onDismiss: () -> Unit
) {
    val scope = rememberCoroutineScope()
    var type by remember { mutableStateOf(initial?.type ?: FirewallRuleType.PREFIX) }
    var name by remember { mutableStateOf(initial?.name.orEmpty()) }
    var value by remember { mutableStateOf(initial?.value.orEmpty()) }
    var threshold by remember { mutableStateOf((initial?.threshold ?: 3).toString()) }
    var window by remember { mutableStateOf((initial?.windowMinutes ?: 10).toString()) }
    var error by remember { mutableStateOf<String?>(null) }
    var impact by remember { mutableStateOf<String?>(null) }

    fun draft() = FirewallDraft(
        name = name,
        type = type,
        value = value,
        threshold = threshold.toIntOrNull() ?: 0,
        windowMinutes = window.toIntOrNull() ?: 0
    )

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "Add rule" else "Edit rule") },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    FirewallRuleType.entries.forEach { option ->
                        FilterChip(
                            selected = type == option,
                            onClick = {
                                type = option
                                error = null
                                impact = null
                            },
                            label = { Text(option.label) }
                        )
                    }
                }

                when (type) {
                    FirewallRuleType.PREFIX -> ValueField(
                        label = "Prefix",
                        help = "Start with + for an international prefix, for example +91140. " +
                            "Without + it matches the start of a number from your own " +
                            "country, for example 140.",
                        value = value,
                        error = error,
                        onChange = { value = it; error = null; impact = null }
                    )

                    FirewallRuleType.COUNTRY_CODE -> ValueField(
                        label = "Country calling code",
                        help = "For example 1 or 44. This is based on the number's prefix, " +
                            "not on where the caller really is.",
                        value = value,
                        error = error,
                        onChange = { value = it; error = null; impact = null }
                    )

                    FirewallRuleType.INTERNATIONAL -> ValueField(
                        label = "Your country calling code (optional)",
                        help = "Blocks numbers with a different country calling code. " +
                            "Leave empty to use your phone's country" +
                            (homeRegion?.let { " ($it)" } ?: "") + ".",
                        value = value,
                        error = error,
                        onChange = { value = it; error = null; impact = null }
                    )

                    FirewallRuleType.PATTERN -> ValueField(
                        label = "Pattern",
                        help = "Digits, X for any digit, and * at the end for anything. " +
                            "Examples: +1900* or 98XXXXX210.",
                        value = value,
                        error = error,
                        onChange = { value = it; error = null; impact = null }
                    )

                    FirewallRuleType.REPEATED_CALLER -> {
                        OutlinedTextField(
                            value = threshold,
                            onValueChange = { threshold = it.filter(Char::isDigit); error = null },
                            label = { Text("Number of calls") },
                            singleLine = true,
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            modifier = Modifier.fillMaxWidth()
                        )
                        OutlinedTextField(
                            value = window,
                            onValueChange = { window = it.filter(Char::isDigit); error = null },
                            label = { Text("Within minutes") },
                            singleLine = true,
                            isError = error != null,
                            supportingText = error?.let { message -> { Text(message) } },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            modifier = Modifier.fillMaxWidth()
                        )
                        Text(
                            text = "Counted in memory only while this rule is on. " +
                                "Nothing is saved.",
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }

                    FirewallRuleType.HIDDEN_PRIVATE,
                    FirewallRuleType.HIDDEN_UNAVAILABLE -> Text(
                        text = "Many carriers do not tell Android whether a caller ID is private " +
                            "or unavailable, so this rule only works when your carrier reports it.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }

                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("Rule name (optional)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                if (type.needsContacts() && type != FirewallRuleType.REPEATED_CALLER) {
                    OutlinedButton(
                        onClick = {
                            scope.launch {
                                impact = when (val result = onPreview(draft())) {
                                    ContactImpact.NeedsPermission ->
                                        "Allow Contacts access in setup to preview this rule."
                                    ContactImpact.NotApplicable ->
                                        "Enter a valid rule first."
                                    is ContactImpact.Counts ->
                                        "${result.matching} of ${result.total} saved numbers match. " +
                                            "Saved contacts are never blocked by this rule."
                                }
                            }
                        }
                    ) { Text("Check against my contacts") }
                    impact?.let { Text(it, style = MaterialTheme.typography.bodyMedium) }
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        when (val result = onSave(draft())) {
                            RuleSaveResult.Saved -> onDismiss()
                            is RuleSaveResult.Invalid -> error = result.message
                        }
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}

@Composable
private fun ValueField(
    label: String,
    help: String,
    value: String,
    error: String?,
    onChange: (String) -> Unit
) {
    OutlinedTextField(
        value = value,
        onValueChange = onChange,
        label = { Text(label) },
        singleLine = true,
        isError = error != null,
        supportingText = { Text(error ?: help) },
        modifier = Modifier.fillMaxWidth()
    )
}

EOF

# ================================================================ TESTS
w $T/domain/firewall/FirewallMatcherTest.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FirewallMatcherTest {

    private fun valid(raw: String) = PhoneNumberNormalizer.normalize(raw) as NormalizedNumber.Valid

    private fun rule(
        type: FirewallRuleType,
        value: String = "",
        threshold: Int = 0,
        window: Int = 0,
        enabled: Boolean = true,
        priority: Int = 1,
        name: String = "r$priority"
    ) = FirewallRule(
        id = priority.toLong(), name = name, type = type, value = value,
        threshold = threshold, windowMinutes = window, enabled = enabled,
        priority = priority, createdAtMillis = 0
    )

    private val inHome = FirewallInput(homeRegion = "IN")

    private fun matches(rule: FirewallRule, number: String, input: FirewallInput = inHome) =
        FirewallMatcher.matches(rule, valid(number), input)

    // ---- country code rule (independent)

    @Test
    fun countryCode_matchesOnlyThatCode() {
        val rule = rule(FirewallRuleType.COUNTRY_CODE, "44")
        assertTrue(matches(rule, "+442071234567"))
        assertFalse(matches(rule, "+919876543210"))
        assertFalse(matches(rule, "+14155550100"))
    }

    @Test
    fun countryCode_acceptsLeadingPlusInTheRule() {
        assertTrue(matches(rule(FirewallRuleType.COUNTRY_CODE, "+1"), "+14155550100"))
    }

    @Test
    fun countryCode_nationalNumbersBelongToTheHomeCountry() {
        assertTrue(matches(rule(FirewallRuleType.COUNTRY_CODE, "91"), "9876543210"))
        assertFalse(matches(rule(FirewallRuleType.COUNTRY_CODE, "44"), "9876543210"))
    }

    // ---- international rule (independent)

    @Test
    fun international_blocksOtherCountriesButNotHome() {
        val rule = rule(FirewallRuleType.INTERNATIONAL)
        assertTrue(matches(rule, "+14155550100"))
        assertTrue(matches(rule, "+442071234567"))
        assertFalse(matches(rule, "+919876543210"))
        assertFalse(matches(rule, "9876543210"))
    }

    @Test
    fun international_withoutAnyHomeCountry_matchesNothing() {
        assertFalse(matches(rule(FirewallRuleType.INTERNATIONAL), "+14155550100", FirewallInput()))
    }

    @Test
    fun international_canUseAnExplicitHomeCode() {
        val rule = rule(FirewallRuleType.INTERNATIONAL, "1")
        assertTrue(matches(rule, "+919876543210", FirewallInput()))
        assertFalse(matches(rule, "+14155550100", FirewallInput()))
    }

    // ---- prefix rule (independent)

    @Test
    fun prefix_withPlus_matchesTheInternationalNumber() {
        val rule = rule(FirewallRuleType.PREFIX, "+91140")
        assertTrue(matches(rule, "+911401234567"))
        assertFalse(matches(rule, "+919876543210"))
    }

    @Test
    fun prefix_withoutPlus_matchesHomeCountryNumbersOnly() {
        val rule = rule(FirewallRuleType.PREFIX, "140")
        assertTrue(matches(rule, "1401234567"))
        assertTrue(matches(rule, "+911401234567"))
        assertFalse(matches(rule, "+921401234567"))
    }

    @Test
    fun prefix_withoutPlus_doesNothingWithoutAHomeCountry() {
        assertFalse(matches(rule(FirewallRuleType.PREFIX, "140"), "1401234567", FirewallInput()))
    }

    @Test
    fun prefix_ignoresFormattingCharacters() {
        assertTrue(matches(rule(FirewallRuleType.PREFIX, "+91 140"), "+911401234567"))
    }

    // ---- pattern rule (independent)

    @Test
    fun pattern_xMatchesAnyDigit() {
        val rule = rule(FirewallRuleType.PATTERN, "98XXXXX210")
        assertTrue(matches(rule, "9876543210"))
        assertFalse(matches(rule, "9976543210"))
        assertFalse(matches(rule, "98765432100"))
    }

    @Test
    fun pattern_trailingStarMatchesAnyEnding() {
        val rule = rule(FirewallRuleType.PATTERN, "+1900*")
        assertTrue(matches(rule, "+19001234567"))
        assertFalse(matches(rule, "+14155550100"))
    }

    @Test
    fun pattern_withPlus_matchesTheFullInternationalNumber() {
        assertTrue(matches(rule(FirewallRuleType.PATTERN, "+9198XXXXX210"), "+919876543210"))
    }

    // ---- repeated caller rule (independent)

    @Test
    fun repeatedCaller_needsEnoughCallsInsideTheWindow() {
        val rule = rule(FirewallRuleType.REPEATED_CALLER, threshold = 3, window = 10)
        val now = 10 * 60_000L
        val three = FirewallInput(callTimesMillis = listOf(now - 9 * 60_000, now - 5 * 60_000, now), nowMillis = now)
        val oneOld = FirewallInput(callTimesMillis = listOf(now - 20 * 60_000, now - 5 * 60_000, now), nowMillis = now)
        assertTrue(matches(rule, "+919876543210", three))
        assertFalse(matches(rule, "+919876543210", oneOld))
    }

    // ---- first match, enable switch and priority

    @Test
    fun disabledRules_areIgnored() {
        val input = FirewallInput(
            rules = listOf(rule(FirewallRuleType.COUNTRY_CODE, "44", enabled = false)),
            homeRegion = "IN"
        )
        assertNull(FirewallMatcher.firstMatch(valid("+442071234567"), input))
    }

    @Test
    fun lowestPriorityValueWins() {
        val input = FirewallInput(
            rules = listOf(
                rule(FirewallRuleType.COUNTRY_CODE, "44", priority = 5, name = "second"),
                rule(FirewallRuleType.PREFIX, "+4420", priority = 2, name = "first")
            ),
            homeRegion = "IN"
        )
        assertEquals("first", FirewallMatcher.firstMatch(valid("+442071234567"), input)?.name)
    }

    @Test
    fun callerIdRules_neverMatchANumber() {
        val input = FirewallInput(
            rules = listOf(
                rule(FirewallRuleType.HIDDEN_PRIVATE),
                rule(FirewallRuleType.HIDDEN_UNAVAILABLE, priority = 2)
            ),
            homeRegion = "IN"
        )
        assertNull(FirewallMatcher.firstMatch(valid("+919876543210"), input))
    }
}
EOF

w $T/domain/firewall/FirewallRuleValidatorTest.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class FirewallRuleValidatorTest {

    private fun draft(
        type: FirewallRuleType,
        value: String = "",
        threshold: Int = 0,
        window: Int = 0
    ) = FirewallDraft(name = "", type = type, value = value, threshold = threshold, windowMinutes = window)

    private fun error(d: FirewallDraft) = FirewallRuleValidator.validate(d)

    @Test
    fun prefix_acceptsInternationalAndLocalForms() {
        assertNull(error(draft(FirewallRuleType.PREFIX, "+91140")))
        assertNull(error(draft(FirewallRuleType.PREFIX, "140")))
        assertNull(error(draft(FirewallRuleType.PREFIX, "+1")))
    }

    @Test
    fun prefix_rejectsEmptyOrTooBroadValues() {
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "")))
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "+")))
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "1")))
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "9+1")))
        assertNotNull(error(draft(FirewallRuleType.PREFIX, "+1234567890123456")))
    }

    @Test
    fun countryCode_mustBeARealCallingCode() {
        assertNull(error(draft(FirewallRuleType.COUNTRY_CODE, "44")))
        assertNull(error(draft(FirewallRuleType.COUNTRY_CODE, "+1")))
        assertNotNull(error(draft(FirewallRuleType.COUNTRY_CODE, "999")))
        assertNotNull(error(draft(FirewallRuleType.COUNTRY_CODE, "")))
        assertNotNull(error(draft(FirewallRuleType.COUNTRY_CODE, "abc")))
    }

    @Test
    fun international_codeIsOptional() {
        assertNull(error(draft(FirewallRuleType.INTERNATIONAL, "")))
        assertNull(error(draft(FirewallRuleType.INTERNATIONAL, "91")))
        assertNotNull(error(draft(FirewallRuleType.INTERNATIONAL, "999")))
    }

    @Test
    fun pattern_cannotMatchEverything() {
        assertNull(error(draft(FirewallRuleType.PATTERN, "+1900*")))
        assertNull(error(draft(FirewallRuleType.PATTERN, "98XXXXX210")))
        assertNotNull(error(draft(FirewallRuleType.PATTERN, "X*")))
        assertNotNull(error(draft(FirewallRuleType.PATTERN, "12*")))
        assertNotNull(error(draft(FirewallRuleType.PATTERN, "9*8")))
        assertNotNull(error(draft(FirewallRuleType.PATTERN, "")))
    }

    @Test
    fun repeatedCaller_limitsAreEnforced() {
        assertNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 3, window = 10)))
        assertNotNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 1, window = 10)))
        assertNotNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 21, window = 10)))
        assertNotNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 3, window = 0)))
        assertNotNull(error(draft(FirewallRuleType.REPEATED_CALLER, threshold = 3, window = 61)))
    }

    @Test
    fun callerIdRules_needNoInput() {
        assertNull(error(draft(FirewallRuleType.HIDDEN_PRIVATE)))
        assertNull(error(draft(FirewallRuleType.HIDDEN_UNAVAILABLE)))
    }
}
EOF

w $T/domain/firewall/RepeatedCallTrackerTest.kt <<'EOF'
package `in`.hariom.callguard.domain.firewall

import org.junit.Assert.assertEquals
import org.junit.Test

class RepeatedCallTrackerTest {

    @Test
    fun recordsCallsPerNumber() {
        val tracker = RepeatedCallTracker()
        tracker.record("+911", 1_000)
        tracker.record("+922", 2_000)
        assertEquals(listOf(1_000L, 3_000L), tracker.record("+911", 3_000))
        assertEquals(listOf(2_000L, 4_000L), tracker.record("+922", 4_000))
    }

    @Test
    fun forgetsCallsOlderThanAnHour() {
        val tracker = RepeatedCallTracker()
        tracker.record("+911", 0)
        val times = tracker.record("+911", 61 * 60_000L)
        assertEquals(listOf(61 * 60_000L), times)
    }

    @Test
    fun keepsOnlyTheMostRecentCallsPerNumber() {
        val tracker = RepeatedCallTracker()
        var last = emptyList<Long>()
        repeat(60) { last = tracker.record("+911", it * 1_000L) }
        assertEquals(50, last.size)
        assertEquals(59_000L, last.last())
    }
}
EOF

w $T/domain/engine/FirewallEngineTest.kt <<'EOF'
package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.firewall.CallerIdPresentation
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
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

class FirewallEngineTest {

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

        override fun observeTrustedCount(): Flow<Int> = flowOf(0)
    }

    private val uk = "+442071234567"

    private fun rule(
        type: FirewallRuleType,
        value: String = "",
        name: String = "My rule",
        enabled: Boolean = true,
        priority: Int = 1
    ) = FirewallRule(1, name, type, value, 0, 0, enabled, priority, 0)

    private fun firewall(
        vararg rules: FirewallRule,
        presentation: CallerIdPresentation = CallerIdPresentation.ALLOWED
    ) = FirewallInput(rules = rules.toList(), homeRegion = "IN", presentation = presentation)

    private fun decide(
        contacts: FakeContacts,
        firewall: FirewallInput,
        number: NormalizedNumber = PhoneNumberNormalizer.normalize(uk),
        mode: ProtectionMode = ProtectionMode.SMART,
        rules: FakeRules = FakeRules()
    ) = runBlocking {
        CallDecisionEngine(contacts, rules).decide(
            isIncoming = true, number = number, enabled = true, mode = mode, firewall = firewall
        )
    }

    private val countryRule = rule(FirewallRuleType.COUNTRY_CODE, "44", name = "Block UK")

    @Test
    fun smart_matchingRule_blocksAnUnsavedCaller() {
        val result = decide(FakeContacts(ContactLookupResult.NotSaved), firewall(countryRule))
        assertEquals(CallAction.BLOCK, result.action)
        assertEquals(DecisionReason.FIREWALL_RULE, result.reason)
        assertEquals("Block UK", result.ruleLabel)
    }

    @Test
    fun smart_matchingRule_neverBlocksASavedContact() {
        val result = decide(FakeContacts(ContactLookupResult.Saved("Asha")), firewall(countryRule))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.SAVED_CONTACT, result.reason)
    }

    @Test
    fun smart_matchingRule_withoutContactsAccess_pausesInsteadOfBlocking() {
        val result = decide(FakeContacts(ContactLookupResult.PermissionMissing), firewall(countryRule))
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.CONTACTS_PERMISSION_MISSING, result.reason)
    }

    @Test
    fun smart_nonMatchingNumber_isNotAffected() {
        val contacts = FakeContacts(ContactLookupResult.NotSaved)
        val result = decide(
            contacts, firewall(countryRule),
            number = PhoneNumberNormalizer.normalize("+919876543210")
        )
        assertEquals(DecisionReason.SMART_NO_RULE_MATCHED, result.reason)
        assertEquals(0, contacts.lookups)
    }

    @Test
    fun smart_disabledRule_doesNothing() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(rule(FirewallRuleType.COUNTRY_CODE, "44", enabled = false))
        )
        assertEquals(DecisionReason.SMART_NO_RULE_MATCHED, result.reason)
    }

    @Test
    fun smart_whitelistedNumber_isNotBlockedByTheFirewall() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved), firewall(countryRule),
            rules = FakeRules(trusted = setOf(uk))
        )
        assertEquals(CallAction.ALLOW, result.action)
        assertEquals(DecisionReason.TRUSTED_NUMBER, result.reason)
    }

    @Test
    fun smart_emergencyNumber_isNotBlockedByTheFirewall() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved), firewall(countryRule),
            rules = FakeRules(emergency = setOf(uk))
        )
        assertEquals(DecisionReason.EMERGENCY_NUMBER, result.reason)
    }

    @Test
    fun strict_ignoresNumberRules_andStillBlocksUnsavedNumbers() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved), firewall(countryRule),
            mode = ProtectionMode.STRICT
        )
        assertEquals(DecisionReason.UNSAVED_STRICT, result.reason)
    }

    @Test
    fun strict_savedContact_isNeverBlockedByTheFirewall() {
        val result = decide(
            FakeContacts(ContactLookupResult.Saved("Asha")), firewall(countryRule),
            mode = ProtectionMode.STRICT
        )
        assertEquals(CallAction.ALLOW, result.action)
    }

    // ---- caller ID rules

    @Test
    fun privateCaller_isBlockedOnlyWhenTheRuleIsOn() {
        val on = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(rule(FirewallRuleType.HIDDEN_PRIVATE, name = "No private"), presentation = CallerIdPresentation.RESTRICTED),
            number = NormalizedNumber.Hidden
        )
        val off = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(presentation = CallerIdPresentation.RESTRICTED),
            number = NormalizedNumber.Hidden
        )
        assertEquals(DecisionReason.FIREWALL_HIDDEN, on.reason)
        assertEquals(CallAction.BLOCK, on.action)
        assertEquals("No private", on.ruleLabel)
        assertEquals(DecisionReason.HIDDEN_NUMBER, off.reason)
        assertEquals(CallAction.ALLOW, off.action)
    }

    @Test
    fun unavailableCaller_isBlockedOnlyByTheUnavailableRule() {
        val unavailable = rule(FirewallRuleType.HIDDEN_UNAVAILABLE)
        val matching = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(unavailable, presentation = CallerIdPresentation.UNKNOWN),
            number = NormalizedNumber.Hidden
        )
        val privateOnly = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(unavailable, presentation = CallerIdPresentation.RESTRICTED),
            number = NormalizedNumber.Hidden
        )
        assertEquals(CallAction.BLOCK, matching.action)
        assertEquals(CallAction.ALLOW, privateOnly.action)
    }

    @Test
    fun payphone_isNeverBlockedByTheCallerIdRules() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(
                rule(FirewallRuleType.HIDDEN_PRIVATE),
                rule(FirewallRuleType.HIDDEN_UNAVAILABLE, priority = 2),
                presentation = CallerIdPresentation.PAYPHONE
            ),
            number = NormalizedNumber.Hidden
        )
        assertEquals(CallAction.ALLOW, result.action)
    }

    @Test
    fun callerIdRule_alsoAppliesInStrictMode() {
        val result = decide(
            FakeContacts(ContactLookupResult.NotSaved),
            firewall(rule(FirewallRuleType.HIDDEN_PRIVATE), presentation = CallerIdPresentation.RESTRICTED),
            number = NormalizedNumber.Hidden,
            mode = ProtectionMode.STRICT
        )
        assertEquals(CallAction.BLOCK, result.action)
    }
}
EOF

echo
echo "Phase 5 files created. Next: commit, push and watch the build."
