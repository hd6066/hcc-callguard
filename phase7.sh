#!/usr/bin/env bash
# HCC CALLGUARD - Phase 7 generator (Automation & Scheduling).
# Run from the repo root (~/hcc-callguard) after the WhatsApp build has passed.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/domain/whatsapp" ]; then
  echo "ERROR: WhatsApp files not found. Run whatsapp.sh first, inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/domain/automation" ]; then
  echo "ERROR: Phase 7 already applied. Not overwriting."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

# ---- Safety gate: the previous work must be pushed and its CI build must have passed.
# Set SKIP_CI_CHECK=1 to bypass (for example when gh is not logged in).
if [ "${SKIP_CI_CHECK:-0}" != "1" ]; then
  if ! command -v gh >/dev/null 2>&1; then
    echo "ERROR: gh not found. Install it or run: SKIP_CI_CHECK=1 bash phase7.sh"; exit 1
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
    echo "If you are sure, bypass with: SKIP_CI_CHECK=1 bash phase7.sh"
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

sed -i 's/?.toIntOrNull() ?: 9$/?.toIntOrNull() ?: 10/; s/?: "0.9.0"$/?: "0.10.0"/' app/build.gradle.kts
rm -f "$B/workers/.gitkeep"

# ================================================================ EDITS TO EXISTING FILES
MANIFEST=app/src/main/AndroidManifest.xml

rep $MANIFEST <<'EOF'
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />
@@@@
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />

    <!-- Lets schedules be restored after a restart. No prompt; it is a normal permission. -->
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
EOF

rep $MANIFEST <<'EOF'
        <!-- Hands a downloaded update to Android's installer. -->
@@@@
        <!-- Re-checks schedules after a restart, a clock or time zone change, or an update.
             These are protected system broadcasts, and the receiver checks the action too. -->
        <receiver
            android:name=".workers.AutomationReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.TIME_SET" />
                <action android:name="android.intent.action.TIMEZONE_CHANGED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
            </intent-filter>
        </receiver>

        <!-- Hands a downloaded update to Android's installer. -->
EOF

# ---- Room: schema v6
rep $B/database/CallGuardMigrations.kt <<'EOF'
    /** v3 -> v4: adds the firewall rules table. Existing data is untouched. */
@@@@
    /** v5 -> v6: schedules and temporary trusted numbers. Existing data is untouched. */
    val MIGRATION_5_6: Migration = object : Migration(5, 6) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `schedules` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`name` TEXT NOT NULL, " +
                    "`days_mask` INTEGER NOT NULL, " +
                    "`start_minute` INTEGER NOT NULL, " +
                    "`end_minute` INTEGER NOT NULL, " +
                    "`mode` TEXT NOT NULL, " +
                    "`profile_id` INTEGER, " +
                    "`enabled` INTEGER NOT NULL, " +
                    "`created_at` INTEGER NOT NULL)"
            )
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `temporary_exceptions` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`normalized_number` TEXT NOT NULL, " +
                    "`match_key` TEXT NOT NULL, " +
                    "`label` TEXT, " +
                    "`expires_at` INTEGER NOT NULL, " +
                    "`created_at` INTEGER NOT NULL)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_temporary_exceptions_match_key` " +
                    "ON `temporary_exceptions` (`match_key`)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_temporary_exceptions_expires_at` " +
                    "ON `temporary_exceptions` (`expires_at`)"
            )
        }
    }

    /** v3 -> v4: adds the firewall rules table. Existing data is untouched. */
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
@@@@
import `in`.hariom.callguard.database.dao.ScheduleDao
import `in`.hariom.callguard.database.dao.TemporaryExceptionDao
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
import `in`.hariom.callguard.database.entity.ScheduleEntity
import `in`.hariom.callguard.database.entity.TemporaryExceptionEntity
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
        FirewallRuleEntity::class
    ],
    version = 5,
@@@@
        FirewallRuleEntity::class,
        ScheduleEntity::class,
        TemporaryExceptionEntity::class
    ],
    version = 6,
EOF

rep $B/database/CallGuardDatabase.kt <<'EOF'
    abstract fun firewallRuleDao(): FirewallRuleDao
@@@@
    abstract fun firewallRuleDao(): FirewallRuleDao
    abstract fun scheduleDao(): ScheduleDao
    abstract fun temporaryExceptionDao(): TemporaryExceptionDao
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
import `in`.hariom.callguard.database.dao.FirewallRuleDao
@@@@
import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.dao.ScheduleDao
import `in`.hariom.callguard.database.dao.TemporaryExceptionDao
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
                CallGuardMigrations.MIGRATION_4_5
@@@@
                CallGuardMigrations.MIGRATION_4_5,
                CallGuardMigrations.MIGRATION_5_6
EOF

rep $B/core/di/DatabaseModule.kt <<'EOF'
        database.firewallRuleDao()
@@@@
        database.firewallRuleDao()

    @Provides
    fun provideScheduleDao(database: CallGuardDatabase): ScheduleDao = database.scheduleDao()

    @Provides
    fun provideTemporaryExceptionDao(database: CallGuardDatabase): TemporaryExceptionDao =
        database.temporaryExceptionDao()
EOF

# ---- DI bindings
rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
@@@@
import `in`.hariom.callguard.data.automation.AutomationStateRepositoryImpl
import `in`.hariom.callguard.data.automation.ProtectionControllerImpl
import `in`.hariom.callguard.data.automation.ScheduleRepositoryImpl
import `in`.hariom.callguard.data.automation.TemporaryExceptionRepositoryImpl
import `in`.hariom.callguard.domain.automation.ProtectionController
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import `in`.hariom.callguard.domain.repository.ScheduleRepository
import `in`.hariom.callguard.domain.repository.TemporaryExceptionRepository
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    ): WhatsAppSettingsRepository
@@@@
    ): WhatsAppSettingsRepository

    @Binds
    @Singleton
    abstract fun bindScheduleRepository(impl: ScheduleRepositoryImpl): ScheduleRepository

    @Binds
    @Singleton
    abstract fun bindTemporaryExceptionRepository(
        impl: TemporaryExceptionRepositoryImpl
    ): TemporaryExceptionRepository

    @Binds
    @Singleton
    abstract fun bindAutomationStateRepository(
        impl: AutomationStateRepositoryImpl
    ): AutomationStateRepository

    @Binds
    @Singleton
    abstract fun bindProtectionController(impl: ProtectionControllerImpl): ProtectionController
EOF

# ---- Re-check schedules when the app starts
rep $B/ui/MainViewModel.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.SettingsRepository
@@@@
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.workers.AutomationScheduler
EOF

rep $B/ui/MainViewModel.kt <<'EOF'
    settings: SettingsRepository
) : ViewModel() {
@@@@
    settings: SettingsRepository,
    automationScheduler: AutomationScheduler
) : ViewModel() {

    init {
        // Recovers from any missed or delayed schedule change each time the app opens.
        automationScheduler.requestReconcile()
    }
EOF

# ---- Screening services bring the protection state up to date before every decision
rep $B/service/HccCallScreeningService.kt <<'EOF'
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
@@@@
import `in`.hariom.callguard.domain.automation.AutomationReconciler
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
    @Inject lateinit var contactLookup: ContactLookupRepository
@@@@
    @Inject lateinit var contactLookup: ContactLookupRepository
    @Inject lateinit var automation: AutomationReconciler
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
                val current = protectionStateRepository.get()
@@@@
                reconcileAutomation()
                val current = protectionStateRepository.get()
EOF

rep $B/service/HccCallScreeningService.kt <<'EOF'
    private fun presentationOf(details: Call.Details): CallerIdPresentation =
@@@@
    /**
     * A schedule may have started or ended while Android was delaying background work. Checking
     * here means a call is always screened with the state the schedules say should apply now.
     */
    private suspend fun reconcileAutomation() {
        try {
            automation.reconcile()
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            // Automation must never stop a call from being screened.
        }
    }

    private fun presentationOf(details: Call.Details): CallerIdPresentation =
EOF

rep $B/service/WhatsAppNotificationService.kt <<'EOF'
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
@@@@
import `in`.hariom.callguard.domain.automation.AutomationReconciler
import `in`.hariom.callguard.domain.engine.CallDecisionEngine
EOF

rep $B/service/WhatsAppNotificationService.kt <<'EOF'
    @Inject lateinit var whatsAppSettings: WhatsAppSettingsRepository
@@@@
    @Inject lateinit var whatsAppSettings: WhatsAppSettingsRepository
    @Inject lateinit var automation: AutomationReconciler
EOF

rep $B/service/WhatsAppNotificationService.kt <<'EOF'
        val state = protectionStateRepository.get()
@@@@
        try {
            automation.reconcile()
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            // Automation must never stop a notification from being handled.
        }
        val state = protectionStateRepository.get()
EOF

# ---- Temporary trusted numbers count as whitelist entries
w $B/data/rules/NumberRuleRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TemporaryExceptionDao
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
    private val blockedDao: BlockedNumberDao,
    private val temporaryDao: TemporaryExceptionDao
) : NumberRuleRepository {

    // The database narrows candidates by a short key; the exact comparison is done here.
    override suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch? =
        blockedDao.findByMatchKey(number.matchKey)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
            ?.let { NumberMatch(it.id, it.label ?: it.normalizedNumber, isEmergency = false) }

    /**
     * Permanent whitelist entries first (an emergency entry wins), then temporary ones that
     * have not expired yet. Temporary entries get a negative id so they never clash.
     */
    override suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch? {
        val matches = trustedDao.findByMatchKey(number.matchKey)
            .filter { sameNumber(it.normalizedNumber, number) }
        val best = matches.firstOrNull { it.isEmergency } ?: matches.firstOrNull()
        if (best != null) return NumberMatch(best.id, best.label ?: best.normalizedNumber, best.isEmergency)

        val temporary = temporaryDao.findActiveByMatchKey(number.matchKey, System.currentTimeMillis())
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
            ?: return null
        return NumberMatch(-temporary.id, temporary.label ?: temporary.normalizedNumber, isEmergency = false)
    }

    override fun observeTrustedCount(): Flow<Int> = trustedDao.observeCount()
}
EOF

# ---- Dashboard banner
rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
import `in`.hariom.callguard.domain.model.StrictModePolicy
@@@@
import `in`.hariom.callguard.domain.model.StrictModePolicy
import `in`.hariom.callguard.features.automation.AutomationBanner
EOF

rep $B/features/dashboard/DashboardScreen.kt <<'EOF'
            EngineNotice()
@@@@
            AutomationBanner(onOpen = { onOpenScreen(Routes.AUTOMATION) })

            EngineNotice()
EOF

rep README.md <<'EOF'
Automation, analytics and backup screens show empty states until their phases are built.
@@@@
**Phase 7: automation.** Schedules (selected weekdays, start and end time, Strict or Smart,
optionally a saved profile), one-tap temporary protection, and temporary trusted numbers that
expire. A schedule switches protection ON when its window starts and puts back what you had
when it ends. If you change protection yourself during a window, that choice is respected
until the window ends. Schedules use WorkManager, are restored after a restart, a time zone
or clock change and an update, and are also re-checked at every incoming call, because Android
may delay background work (battery saver, Doze). Analytics and backup screens show empty
states until their phases are built.
EOF

rep CHANGELOG.md <<'EOF'
## [0.9.0] - WhatsApp management
@@@@
## [0.10.0] - Phase 7

### Added
- Automation screen: schedules with weekdays, start and end time (also overnight), Strict or
  Smart mode or a saved profile; create, edit, delete, enable or disable, next start shown.
- Temporary protection for 30 minutes to 8 hours, in Strict or Smart mode.
- Temporary trusted numbers that expire after 1 hour, 4 hours, 24 hours or 7 days.
- A schedule turns protection ON for its window and restores the previous state afterwards.
  A manual change during the window is detected and never overridden.
- WorkManager scheduling, with recovery after restart, time zone or clock changes, app update
  and delayed work (the state is also checked at every incoming call and when the app opens).
- Dashboard banner while automation is active.
- RECEIVE_BOOT_COMPLETED permission (normal, no prompt) for restoring schedules.
- Room schema v6 with real migration. Unit tests for the schedule calculator and the
  automation rules (manual override, restore, profiles, temporary protection).

### Notes
- Android may delay WorkManager by minutes or more; exact alarms are not used because they
  need a special permission. Calls are always screened with the state the schedules require.

## [0.9.0] - WhatsApp management
EOF

# ================================================================ DOMAIN: automation
w $B/domain/automation/Schedule.kt <<'EOF'
package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.DayOfWeek

data class Schedule(
    val id: Long,
    val name: String,
    val days: Set<DayOfWeek>,
    val startMinute: Int,
    val endMinute: Int,
    val mode: ProtectionMode,
    val profileId: Long?,
    val enabled: Boolean
)

/** What the user entered in the schedule editor. */
data class ScheduleDraft(
    val name: String,
    val days: Set<DayOfWeek>,
    val startMinute: Int,
    val endMinute: Int,
    val mode: ProtectionMode,
    val profileId: Long?
)

/** Days of the week stored as bits: Monday is bit 0 and Sunday is bit 6. */
object DaysMask {
    fun encode(days: Set<DayOfWeek>): Int = days.fold(0) { mask, day -> mask or (1 shl (day.value - 1)) }

    fun decode(mask: Int): Set<DayOfWeek> =
        DayOfWeek.values().filter { mask and (1 shl (it.value - 1)) != 0 }.toSet()
}
EOF

w $B/domain/automation/ScheduleCalculator.kt <<'EOF'
package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.LocalDate
import java.time.ZonedDateTime

/** One run of a schedule, from [start] up to but not including [end]. */
data class ScheduleWindow(val start: ZonedDateTime, val end: ZonedDateTime)

/**
 * Pure time arithmetic in the phone's own time zone, so a schedule that says 22:00 always means
 * 22:00 on the wall clock. A window whose end is not after its start runs past midnight and
 * belongs to the day it starts on.
 */
object ScheduleCalculator {

    private const val SEARCH_DAYS = 8L

    /** The window of [schedule] that contains [now], or null. Disabled schedules are not skipped here. */
    fun activeWindow(schedule: Schedule, now: ZonedDateTime): ScheduleWindow? {
        for (offset in 0L..1L) {
            val date = now.toLocalDate().minusDays(offset)
            if (date.dayOfWeek !in schedule.days) continue
            val window = windowOn(schedule, date, now)
            if (!now.isBefore(window.start) && now.isBefore(window.end)) return window
        }
        return null
    }

    /** The next time a window of [schedule] begins, strictly after [now]. */
    fun nextStart(schedule: Schedule, now: ZonedDateTime): ZonedDateTime? {
        if (schedule.days.isEmpty()) return null
        for (offset in 0L..SEARCH_DAYS) {
            val date = now.toLocalDate().plusDays(offset)
            if (date.dayOfWeek !in schedule.days) continue
            val start = windowOn(schedule, date, now).start
            if (start.isAfter(now)) return start
        }
        return null
    }

    /** Among the enabled schedules active now: Strict first, then the lowest id. */
    fun pickActive(
        schedules: List<Schedule>,
        resolveMode: (Schedule) -> ProtectionMode,
        now: ZonedDateTime
    ): Pair<Schedule, ScheduleWindow>? = schedules
        .filter { it.enabled }
        .mapNotNull { schedule -> activeWindow(schedule, now)?.let { schedule to it } }
        .sortedWith(
            compareBy<Pair<Schedule, ScheduleWindow>> { resolveMode(it.first) != ProtectionMode.STRICT }
                .thenBy { it.first.id }
        )
        .firstOrNull()

    /** The next moment (epoch millis) at which any enabled schedule starts or ends. */
    fun nextBoundaryMillis(schedules: List<Schedule>, now: ZonedDateTime): Long? =
        schedules.filter { it.enabled }
            .flatMap { schedule ->
                listOfNotNull(
                    activeWindow(schedule, now)?.end,
                    nextStart(schedule, now)
                )
            }
            .minOfOrNull { it.toInstant().toEpochMilli() }

    private fun windowOn(schedule: Schedule, date: LocalDate, reference: ZonedDateTime): ScheduleWindow {
        val zone = reference.zone
        val start = date.atStartOfDay(zone).plusMinutes(schedule.startMinute.toLong())
        val endDate = if (schedule.endMinute > schedule.startMinute) date else date.plusDays(1)
        val end = endDate.atStartOfDay(zone).plusMinutes(schedule.endMinute.toLong())
        return ScheduleWindow(start, end)
    }
}
EOF

w $B/domain/automation/ScheduleValidator.kt <<'EOF'
package `in`.hariom.callguard.domain.automation

import java.time.DayOfWeek
import java.time.format.TextStyle
import java.util.Locale

object ScheduleValidator {

    const val MINUTES_PER_DAY = 24 * 60

    /** Returns a message for the user, or null when the schedule is acceptable. */
    fun validate(draft: ScheduleDraft): String? = when {
        draft.days.isEmpty() -> "Choose at least one day."
        draft.startMinute !in 0 until MINUTES_PER_DAY ||
            draft.endMinute !in 0 until MINUTES_PER_DAY -> "Choose a valid start and end time."
        draft.startMinute == draft.endMinute -> "The start and end time must be different."
        else -> null
    }
}

object ScheduleDescriber {

    private val WEEKDAYS = setOf(
        DayOfWeek.MONDAY, DayOfWeek.TUESDAY, DayOfWeek.WEDNESDAY, DayOfWeek.THURSDAY, DayOfWeek.FRIDAY
    )
    private val WEEKEND = setOf(DayOfWeek.SATURDAY, DayOfWeek.SUNDAY)

    fun formatMinute(minute: Int): String = "%02d:%02d".format(minute / 60, minute % 60)

    fun days(days: Set<DayOfWeek>, locale: Locale = Locale.getDefault()): String = when {
        days.size == 7 -> "Every day"
        days == WEEKDAYS -> "Weekdays"
        days == WEEKEND -> "Weekends"
        else -> days.sortedBy { it.value }.joinToString(", ") { it.getDisplayName(TextStyle.SHORT, locale) }
    }

    fun defaultName(draft: ScheduleDraft): String =
        "${days(draft.days)} ${formatMinute(draft.startMinute)}-${formatMinute(draft.endMinute)}"
}
EOF

w $B/domain/automation/AutomationState.kt <<'EOF'
package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.SmartRules

/** The settings automation reads and changes. */
data class ProtectionSnapshot(
    val enabled: Boolean,
    val mode: ProtectionMode,
    val rules: SmartRules
)

/** "Protect me until [untilMillis]". */
data class TemporaryProtection(
    val untilMillis: Long,
    val mode: ProtectionMode
)

/**
 * What automation is doing right now, so it can undo itself correctly.
 * [previous] is what the user had before the window began. [appliedEnabled] and [appliedMode]
 * are what automation set; if the settings later differ, the user changed them and automation
 * leaves them alone ([manualOverride]).
 */
data class AutomationState(
    val activeKey: String? = null,
    val activeName: String = "",
    val activeUntilMillis: Long = 0L,
    val activeMode: ProtectionMode = ProtectionMode.SMART,
    val previous: ProtectionSnapshot? = null,
    val appliedEnabled: Boolean = false,
    val appliedMode: ProtectionMode = ProtectionMode.SMART,
    val appliedRules: Boolean = false,
    val manualOverride: Boolean = false,
    val temporary: TemporaryProtection? = null
)

data class ReconcileResult(val nextBoundaryMillis: Long?)

interface ProtectionController {
    suspend fun current(): ProtectionSnapshot
    suspend fun apply(snapshot: ProtectionSnapshot)
}
EOF

w $B/domain/automation/AutomationReconciler.kt <<'EOF'
package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import `in`.hariom.callguard.domain.repository.ProfileRepository
import `in`.hariom.callguard.domain.repository.ScheduleRepository
import `in`.hariom.callguard.domain.repository.TemporaryExceptionRepository
import java.time.Instant
import java.time.ZoneId
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Makes the protection settings match the schedules for the given moment. It is idempotent and
 * works from the clock, not from "an alarm fired", so it recovers from delayed work, restarts and
 * clock changes by simply running again.
 *
 * Rules:
 * - A window turns protection ON in its mode. The user's previous settings are remembered.
 * - When the window ends the previous settings come back, unless the user changed protection
 *   themselves during the window. A manual change is never overridden.
 * - A schedule is explicit user configuration, so it may switch protection ON even if it was off
 *   before the window. Nothing else turns protection on.
 */
@Singleton
class AutomationReconciler @Inject constructor(
    private val controller: ProtectionController,
    private val schedules: ScheduleRepository,
    private val profiles: ProfileRepository,
    private val states: AutomationStateRepository,
    private val exceptions: TemporaryExceptionRepository
) {

    private val mutex = Mutex()

    private data class Desired(
        val key: String,
        val name: String,
        val untilMillis: Long,
        val mode: ProtectionMode,
        val profile: ProtectionProfile?
    )

    suspend fun reconcile(
        nowMillis: Long = System.currentTimeMillis(),
        zone: ZoneId = ZoneId.systemDefault()
    ): ReconcileResult = mutex.withLock {
        val now = Instant.ofEpochMilli(nowMillis).atZone(zone)
        var state = states.get()

        val temporary = state.temporary?.takeIf { it.untilMillis > nowMillis }
        if (state.temporary != null && temporary == null) state = state.copy(temporary = null)

        val enabledSchedules = schedules.enabledSchedules()
        val allProfiles = if (enabledSchedules.any { it.profileId != null }) {
            profiles.observeAll().first()
        } else {
            emptyList()
        }
        val desired = chooseDesired(temporary, enabledSchedules, allProfiles, now)

        if (state.activeKey != null && (desired == null || desired.key != state.activeKey)) {
            state = endWindow(state)
        }
        if (state.activeKey == null && desired != null) {
            state = startWindow(state, desired)
        } else if (state.activeKey != null && desired != null) {
            val live = controller.current()
            state = state.copy(
                activeUntilMillis = desired.untilMillis,
                manualOverride = state.manualOverride ||
                    live.enabled != state.appliedEnabled ||
                    live.mode != state.appliedMode
            )
        }
        states.set(state)
        exceptions.deleteExpired(nowMillis)

        val nextBoundary = listOfNotNull(
            ScheduleCalculator.nextBoundaryMillis(enabledSchedules, now),
            temporary?.untilMillis
        ).minOrNull()
        ReconcileResult(nextBoundary)
    }

    suspend fun startTemporary(
        mode: ProtectionMode,
        durationMillis: Long,
        nowMillis: Long = System.currentTimeMillis(),
        zone: ZoneId = ZoneId.systemDefault()
    ): ReconcileResult {
        mutex.withLock {
            val temporary = TemporaryProtection(nowMillis + durationMillis, mode)
            states.set(states.get().copy(temporary = temporary))
        }
        return reconcile(nowMillis, zone)
    }

    suspend fun cancelTemporary(
        nowMillis: Long = System.currentTimeMillis(),
        zone: ZoneId = ZoneId.systemDefault()
    ): ReconcileResult {
        mutex.withLock { states.set(states.get().copy(temporary = null)) }
        return reconcile(nowMillis, zone)
    }

    private fun chooseDesired(
        temporary: TemporaryProtection?,
        schedules: List<Schedule>,
        profiles: List<ProtectionProfile>,
        now: java.time.ZonedDateTime
    ): Desired? {
        if (temporary != null) {
            return Desired("temporary", "Temporary protection", temporary.untilMillis, temporary.mode, null)
        }
        fun profileOf(schedule: Schedule) = profiles.firstOrNull { it.id == schedule.profileId }
        val picked = ScheduleCalculator.pickActive(
            schedules = schedules,
            resolveMode = { profileOf(it)?.mode ?: it.mode },
            now = now
        ) ?: return null
        val (schedule, window) = picked
        val profile = profileOf(schedule)
        return Desired(
            key = "schedule:${schedule.id}",
            name = schedule.name,
            untilMillis = window.end.toInstant().toEpochMilli(),
            mode = profile?.mode ?: schedule.mode,
            profile = profile
        )
    }

    private suspend fun startWindow(state: AutomationState, desired: Desired): AutomationState {
        val before = controller.current()
        val rules = desired.profile?.rules
        controller.apply(ProtectionSnapshot(enabled = true, mode = desired.mode, rules = rules ?: before.rules))
        return state.copy(
            activeKey = desired.key,
            activeName = desired.name,
            activeUntilMillis = desired.untilMillis,
            activeMode = desired.mode,
            previous = before,
            appliedEnabled = true,
            appliedMode = desired.mode,
            appliedRules = rules != null,
            manualOverride = false
        )
    }

    private suspend fun endWindow(state: AutomationState): AutomationState {
        val live = controller.current()
        val untouched = !state.manualOverride &&
            live.enabled == state.appliedEnabled &&
            live.mode == state.appliedMode
        val previous = state.previous
        if (untouched && previous != null) {
            controller.apply(if (state.appliedRules) previous else previous.copy(rules = live.rules))
        }
        return state.copy(
            activeKey = null,
            activeName = "",
            previous = null,
            appliedRules = false,
            manualOverride = false
        )
    }
}
EOF

w $B/domain/automation/TemporaryException.kt <<'EOF'
package `in`.hariom.callguard.domain.automation

/** A number that is trusted until [expiresAtMillis], then forgotten. */
data class TemporaryException(
    val id: Long,
    val number: String,
    val label: String,
    val expiresAtMillis: Long
) {
    val title: String
        get() = label.ifBlank { number }
}
EOF

w $B/domain/repository/AutomationRepositories.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.automation.AutomationState
import `in`.hariom.callguard.domain.automation.Schedule
import `in`.hariom.callguard.domain.automation.ScheduleDraft
import `in`.hariom.callguard.domain.automation.TemporaryException
import `in`.hariom.callguard.domain.model.SaveResult
import kotlinx.coroutines.flow.Flow

interface ScheduleRepository {
    fun observeAll(): Flow<List<Schedule>>
    suspend fun enabledSchedules(): List<Schedule>
    suspend fun add(draft: ScheduleDraft): Long
    suspend fun update(id: Long, draft: ScheduleDraft)
    suspend fun setEnabled(id: Long, enabled: Boolean)
    suspend fun delete(id: Long)
}

interface TemporaryExceptionRepository {
    fun observeActive(nowMillis: Long): Flow<List<TemporaryException>>
    suspend fun add(rawNumber: String, label: String, durationMillis: Long): SaveResult
    suspend fun delete(id: Long)
    suspend fun deleteExpired(nowMillis: Long)
}

interface AutomationStateRepository {
    val state: Flow<AutomationState>
    suspend fun get(): AutomationState
    suspend fun set(state: AutomationState)
}
EOF

# ================================================================ DATABASE
w $B/database/entity/ScheduleEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "schedules")
data class ScheduleEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "name")
    val name: String,
    @ColumnInfo(name = "days_mask")
    val daysMask: Int,
    @ColumnInfo(name = "start_minute")
    val startMinute: Int,
    @ColumnInfo(name = "end_minute")
    val endMinute: Int,
    @ColumnInfo(name = "mode")
    val mode: String,
    @ColumnInfo(name = "profile_id")
    val profileId: Long?,
    @ColumnInfo(name = "enabled")
    val enabled: Boolean,
    @ColumnInfo(name = "created_at")
    val createdAtMillis: Long
)
EOF

w $B/database/entity/TemporaryExceptionEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "temporary_exceptions",
    indices = [Index(value = ["match_key"]), Index(value = ["expires_at"])]
)
data class TemporaryExceptionEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "normalized_number")
    val normalizedNumber: String,
    @ColumnInfo(name = "match_key")
    val matchKey: String,
    @ColumnInfo(name = "label")
    val label: String?,
    @ColumnInfo(name = "expires_at")
    val expiresAtMillis: Long,
    @ColumnInfo(name = "created_at")
    val createdAtMillis: Long
)
EOF

w $B/database/dao/ScheduleDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Update
import `in`.hariom.callguard.database.entity.ScheduleEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface ScheduleDao {
    @Insert
    suspend fun insert(entity: ScheduleEntity): Long

    @Update
    suspend fun update(entity: ScheduleEntity)

    @Query("DELETE FROM schedules WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT * FROM schedules WHERE id = :id")
    suspend fun findById(id: Long): ScheduleEntity?

    @Query("SELECT * FROM schedules ORDER BY start_minute ASC, id ASC")
    fun observeAll(): Flow<List<ScheduleEntity>>

    @Query("SELECT * FROM schedules WHERE enabled = 1 ORDER BY id ASC")
    suspend fun enabled(): List<ScheduleEntity>

    @Query("UPDATE schedules SET enabled = :enabled WHERE id = :id")
    suspend fun setEnabled(id: Long, enabled: Boolean)
}
EOF

w $B/database/dao/TemporaryExceptionDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import `in`.hariom.callguard.database.entity.TemporaryExceptionEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface TemporaryExceptionDao {
    @Insert
    suspend fun insert(entity: TemporaryExceptionEntity): Long

    @Query("DELETE FROM temporary_exceptions WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("DELETE FROM temporary_exceptions WHERE expires_at <= :nowMillis")
    suspend fun deleteExpired(nowMillis: Long)

    @Query("SELECT * FROM temporary_exceptions WHERE match_key = :matchKey AND expires_at > :nowMillis")
    suspend fun findActiveByMatchKey(matchKey: String, nowMillis: Long): List<TemporaryExceptionEntity>

    @Query("SELECT * FROM temporary_exceptions WHERE expires_at > :nowMillis ORDER BY expires_at ASC")
    fun observeActive(nowMillis: Long): Flow<List<TemporaryExceptionEntity>>
}
EOF

# ================================================================ DATA
w $B/data/automation/ScheduleRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.automation

import `in`.hariom.callguard.database.dao.ScheduleDao
import `in`.hariom.callguard.database.entity.ScheduleEntity
import `in`.hariom.callguard.domain.automation.DaysMask
import `in`.hariom.callguard.domain.automation.Schedule
import `in`.hariom.callguard.domain.automation.ScheduleDescriber
import `in`.hariom.callguard.domain.automation.ScheduleDraft
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.ScheduleRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class ScheduleRepositoryImpl @Inject constructor(
    private val dao: ScheduleDao
) : ScheduleRepository {

    override fun observeAll(): Flow<List<Schedule>> =
        dao.observeAll().map { rows -> rows.map { it.toSchedule() } }

    override suspend fun enabledSchedules(): List<Schedule> = dao.enabled().map { it.toSchedule() }

    override suspend fun add(draft: ScheduleDraft): Long = dao.insert(
        ScheduleEntity(
            name = draft.name.trim().ifBlank { ScheduleDescriber.defaultName(draft) },
            daysMask = DaysMask.encode(draft.days),
            startMinute = draft.startMinute,
            endMinute = draft.endMinute,
            mode = draft.mode.name,
            profileId = draft.profileId,
            enabled = true,
            createdAtMillis = System.currentTimeMillis()
        )
    )

    override suspend fun update(id: Long, draft: ScheduleDraft) {
        val current = dao.findById(id) ?: return
        dao.update(
            current.copy(
                name = draft.name.trim().ifBlank { ScheduleDescriber.defaultName(draft) },
                daysMask = DaysMask.encode(draft.days),
                startMinute = draft.startMinute,
                endMinute = draft.endMinute,
                mode = draft.mode.name,
                profileId = draft.profileId
            )
        )
    }

    override suspend fun setEnabled(id: Long, enabled: Boolean) = dao.setEnabled(id, enabled)

    override suspend fun delete(id: Long) = dao.deleteById(id)

    private fun ScheduleEntity.toSchedule() = Schedule(
        id = id,
        name = name,
        days = DaysMask.decode(daysMask),
        startMinute = startMinute,
        endMinute = endMinute,
        mode = ProtectionMode.fromName(mode),
        profileId = profileId,
        enabled = enabled
    )
}
EOF

w $B/data/automation/TemporaryExceptionRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.automation

import `in`.hariom.callguard.data.rules.sameNumber
import `in`.hariom.callguard.database.dao.TemporaryExceptionDao
import `in`.hariom.callguard.database.entity.TemporaryExceptionEntity
import `in`.hariom.callguard.domain.automation.TemporaryException
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.TemporaryExceptionRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class TemporaryExceptionRepositoryImpl @Inject constructor(
    private val dao: TemporaryExceptionDao
) : TemporaryExceptionRepository {

    override fun observeActive(nowMillis: Long): Flow<List<TemporaryException>> =
        dao.observeActive(nowMillis).map { rows ->
            rows.map { TemporaryException(it.id, it.normalizedNumber, it.label.orEmpty(), it.expiresAtMillis) }
        }

    override suspend fun add(rawNumber: String, label: String, durationMillis: Long): SaveResult {
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val now = System.currentTimeMillis()
        val duplicate = dao.findActiveByMatchKey(number.matchKey, now)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) {
            return SaveResult.Duplicate(
                NumberEntry(duplicate.id, duplicate.normalizedNumber, duplicate.label.orEmpty(), false, duplicate.createdAtMillis)
            )
        }
        val id = dao.insert(
            TemporaryExceptionEntity(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null },
                expiresAtMillis = now + durationMillis,
                createdAtMillis = now
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun delete(id: Long) = dao.deleteById(id)

    override suspend fun deleteExpired(nowMillis: Long) = dao.deleteExpired(nowMillis)
}
EOF

w $B/data/automation/ProtectionControllerImpl.kt <<'EOF'
package `in`.hariom.callguard.data.automation

import `in`.hariom.callguard.domain.automation.ProtectionController
import `in`.hariom.callguard.domain.automation.ProtectionSnapshot
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.first

@Singleton
class ProtectionControllerImpl @Inject constructor(
    private val settings: SettingsRepository,
    private val smartRules: SmartRulesRepository
) : ProtectionController {

    override suspend fun current(): ProtectionSnapshot = ProtectionSnapshot(
        enabled = settings.protectionEnabled.first(),
        mode = settings.protectionMode.first(),
        rules = smartRules.get()
    )

    override suspend fun apply(snapshot: ProtectionSnapshot) {
        settings.setProtectionMode(snapshot.mode)
        smartRules.set(snapshot.rules)
        settings.setProtectionEnabled(snapshot.enabled)
    }
}
EOF

w $B/data/automation/AutomationStateRepositoryImpl.kt <<'EOF'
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
EOF

# ================================================================ WORKERS
w $B/workers/AutomationScheduler.kt <<'EOF'
package `in`.hariom.callguard.workers

import android.content.Context
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import dagger.hilt.android.qualifiers.ApplicationContext
import java.util.concurrent.TimeUnit
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Plans the next automation check with WorkManager. Android decides the exact moment and may
 * delay it, which is why the state is also re-checked at every incoming call and app start.
 */
@Singleton
class AutomationScheduler @Inject constructor(
    @ApplicationContext private val context: Context
) {

    /** Run a check as soon as possible. */
    fun requestReconcile() = enqueueImmediate(WorkManager.getInstance(context))

    /** Run the next check at [atMillis], or after a few hours if nothing is planned. */
    fun scheduleNext(atMillis: Long?, nowMillis: Long = System.currentTimeMillis()) {
        val wanted = (atMillis ?: (nowMillis + MAX_WAIT_MILLIS)) - nowMillis
        val delay = wanted.coerceIn(MIN_WAIT_MILLIS, MAX_WAIT_MILLIS)
        WorkManager.getInstance(context).enqueueUniqueWork(
            NEXT_WORK,
            ExistingWorkPolicy.REPLACE,
            OneTimeWorkRequestBuilder<AutomationWorker>()
                .setInitialDelay(delay, TimeUnit.MILLISECONDS)
                .build()
        )
    }

    companion object {
        private const val IMMEDIATE_WORK = "automation_immediate"
        private const val NEXT_WORK = "automation_next"
        private const val MIN_WAIT_MILLIS = 30_000L
        private const val MAX_WAIT_MILLIS = 6 * 60 * 60 * 1000L

        fun enqueueImmediate(workManager: WorkManager) {
            workManager.enqueueUniqueWork(
                IMMEDIATE_WORK,
                ExistingWorkPolicy.REPLACE,
                OneTimeWorkRequestBuilder<AutomationWorker>().build()
            )
        }
    }
}
EOF

w $B/workers/AutomationWorker.kt <<'EOF'
package `in`.hariom.callguard.workers

import android.content.Context
import androidx.hilt.work.HiltWorker
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import dagger.assisted.Assisted
import dagger.assisted.AssistedInject
import `in`.hariom.callguard.domain.automation.AutomationReconciler
import kotlinx.coroutines.CancellationException

@HiltWorker
class AutomationWorker @AssistedInject constructor(
    @Assisted appContext: Context,
    @Assisted params: WorkerParameters,
    private val reconciler: AutomationReconciler,
    private val scheduler: AutomationScheduler
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result = try {
        val result = reconciler.reconcile()
        scheduler.scheduleNext(result.nextBoundaryMillis)
        Result.success()
    } catch (error: CancellationException) {
        throw error
    } catch (error: Exception) {
        Result.retry()
    }
}
EOF

w $B/workers/AutomationReceiver.kt <<'EOF'
package `in`.hariom.callguard.workers

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.work.WorkManager

/**
 * After a restart, a clock or time zone change, or an app update, schedules must be checked
 * again. This only queues a check; the work itself runs in [AutomationWorker].
 */
class AutomationReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action !in HANDLED_ACTIONS) return
        AutomationScheduler.enqueueImmediate(WorkManager.getInstance(context))
    }

    private companion object {
        val HANDLED_ACTIONS = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_MY_PACKAGE_REPLACED
        )
    }
}
EOF

# ================================================================ FEATURE: AUTOMATION UI
w $B/features/automation/AutomationViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.automation

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.automation.AutomationReconciler
import `in`.hariom.callguard.domain.automation.AutomationState
import `in`.hariom.callguard.domain.automation.Schedule
import `in`.hariom.callguard.domain.automation.ScheduleCalculator
import `in`.hariom.callguard.domain.automation.ScheduleDraft
import `in`.hariom.callguard.domain.automation.ScheduleValidator
import `in`.hariom.callguard.domain.automation.TemporaryException
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import `in`.hariom.callguard.domain.repository.ProfileRepository
import `in`.hariom.callguard.domain.repository.ScheduleRepository
import `in`.hariom.callguard.domain.repository.TemporaryExceptionRepository
import `in`.hariom.callguard.workers.AutomationScheduler
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import javax.inject.Inject
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class ScheduleItem(
    val schedule: Schedule,
    val activeUntil: ZonedDateTime?,
    val nextStart: ZonedDateTime?
)

@OptIn(ExperimentalCoroutinesApi::class)
@HiltViewModel
class AutomationViewModel @Inject constructor(
    private val scheduleRepository: ScheduleRepository,
    private val exceptionRepository: TemporaryExceptionRepository,
    profileRepository: ProfileRepository,
    stateRepository: AutomationStateRepository,
    private val reconciler: AutomationReconciler,
    private val scheduler: AutomationScheduler
) : ViewModel() {

    /** Refreshes the "next start" lines and expired entries every 30 seconds. */
    private fun ticker() = flow {
        while (true) {
            emit(System.currentTimeMillis())
            delay(30_000)
        }
    }

    val schedules: StateFlow<List<ScheduleItem>> = combine(scheduleRepository.observeAll(), ticker()) { list, now ->
        val moment = Instant.ofEpochMilli(now).atZone(ZoneId.systemDefault())
        list.map { schedule ->
            ScheduleItem(
                schedule = schedule,
                activeUntil = ScheduleCalculator.activeWindow(schedule, moment)?.end,
                nextStart = ScheduleCalculator.nextStart(schedule, moment)
            )
        }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val profiles: StateFlow<List<ProtectionProfile>> = profileRepository.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val automation: StateFlow<AutomationState> = stateRepository.state
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), AutomationState())

    val exceptions: StateFlow<List<TemporaryException>> = ticker()
        .flatMapLatest { now -> exceptionRepository.observeActive(now) }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    /** Returns a message when the schedule is not valid, or null once it is saved. */
    suspend fun saveSchedule(id: Long?, draft: ScheduleDraft): String? {
        val problem = ScheduleValidator.validate(draft)
        if (problem != null) return problem
        if (id == null) scheduleRepository.add(draft) else scheduleRepository.update(id, draft)
        reconcileNow()
        return null
    }

    fun setScheduleEnabled(id: Long, enabled: Boolean) {
        viewModelScope.launch {
            scheduleRepository.setEnabled(id, enabled)
            reconcileNow()
        }
    }

    fun deleteSchedule(id: Long) {
        viewModelScope.launch {
            scheduleRepository.delete(id)
            reconcileNow()
        }
    }

    fun startTemporary(mode: ProtectionMode, minutes: Int) {
        viewModelScope.launch {
            val result = reconciler.startTemporary(mode, minutes * 60_000L)
            scheduler.scheduleNext(result.nextBoundaryMillis)
        }
    }

    fun cancelTemporary() {
        viewModelScope.launch {
            val result = reconciler.cancelTemporary()
            scheduler.scheduleNext(result.nextBoundaryMillis)
        }
    }

    suspend fun addException(number: String, label: String, minutes: Int): SaveResult =
        exceptionRepository.add(number, label, minutes * 60_000L)

    fun deleteException(id: Long) {
        viewModelScope.launch { exceptionRepository.delete(id) }
    }

    private suspend fun reconcileNow() {
        val result = reconciler.reconcile()
        scheduler.scheduleNext(result.nextBoundaryMillis)
    }
}
EOF

w $B/features/automation/AutomationBanner.kt <<'EOF'
package `in`.hariom.callguard.features.automation

import android.text.format.DateUtils
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.ViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.automation.AutomationState
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import `in`.hariom.callguard.ui.components.PremiumCard
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn

@HiltViewModel
class AutomationBannerViewModel @Inject constructor(
    repository: AutomationStateRepository
) : ViewModel() {
    val state: StateFlow<AutomationState> = repository.state
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), AutomationState())
}

/** Shown on the Dashboard only while a schedule or temporary protection is running. */
@Composable
fun AutomationBanner(
    onOpen: () -> Unit,
    viewModel: AutomationBannerViewModel = hiltViewModel()
) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    if (state.activeKey == null) return

    val context = LocalContext.current
    val until = DateUtils.formatDateTime(
        context,
        state.activeUntilMillis,
        DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_WEEKDAY or DateUtils.FORMAT_ABBREV_WEEKDAY
    )
    val mode = if (state.activeMode == ProtectionMode.STRICT) "Strict" else "Smart"

    PremiumCard(onClick = onOpen) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text("Automation: ${state.activeName}", style = MaterialTheme.typography.titleMedium)
            Text(
                text = if (state.manualOverride) {
                    "You changed protection yourself, so automation will not change it again " +
                        "until this ends ($until)."
                } else {
                    "Protection is ON in $mode mode until $until."
                },
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}
EOF

w $B/features/automation/AutomationScreen.kt <<'EOF'
@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.automation

import android.app.Activity
import android.app.TimePickerDialog
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.provider.ContactsContract
import android.text.format.DateUtils
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.compose.material.icons.filled.Schedule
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.automation.AutomationState
import `in`.hariom.callguard.domain.automation.Schedule
import `in`.hariom.callguard.domain.automation.ScheduleDescriber
import `in`.hariom.callguard.domain.automation.ScheduleDraft
import `in`.hariom.callguard.domain.automation.TemporaryException
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.features.lists.readPickedContact
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import java.time.DayOfWeek
import java.time.ZonedDateTime
import java.time.format.TextStyle
import java.util.Locale
import kotlinx.coroutines.launch

private val TEMPORARY_MINUTES = listOf(30 to "30 min", 60 to "1 hour", 120 to "2 hours", 480 to "8 hours")
private val EXCEPTION_MINUTES = listOf(60 to "1 hour", 240 to "4 hours", 1_440 to "24 hours", 10_080 to "7 days")

private fun modeLabel(mode: ProtectionMode) = if (mode == ProtectionMode.STRICT) "Strict" else "Smart"

private fun formatMoment(context: Context, moment: ZonedDateTime): String =
    DateUtils.formatDateTime(
        context,
        moment.toInstant().toEpochMilli(),
        DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_WEEKDAY or DateUtils.FORMAT_ABBREV_WEEKDAY or
            DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_ABBREV_MONTH
    )

@Composable
fun AutomationScreen(
    onBack: () -> Unit,
    viewModel: AutomationViewModel = hiltViewModel()
) {
    val schedules by viewModel.schedules.collectAsStateWithLifecycle()
    val profiles by viewModel.profiles.collectAsStateWithLifecycle()
    val state by viewModel.automation.collectAsStateWithLifecycle()
    val exceptions by viewModel.exceptions.collectAsStateWithLifecycle()
    val context = LocalContext.current

    var addingSchedule by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<Schedule?>(null) }
    var deleting by remember { mutableStateOf<Schedule?>(null) }
    var addingException by remember { mutableStateOf(false) }

    ScreenScaffold(title = "Automation", onBack = onBack) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Text(
                    text = "A schedule switches protection ON when its window starts and puts " +
                        "back what you had when it ends. If you change protection yourself " +
                        "during a window, your choice is kept until the window ends. Android " +
                        "may start a schedule a little late to save battery, but every call is " +
                        "checked against the schedules first. Times use your phone's clock " +
                        "(24-hour).",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }

            item { StatusCard(state = state, context = context) }

            item { SectionHeader("Temporary protection") }
            item {
                TemporaryCard(
                    state = state,
                    context = context,
                    onStart = viewModel::startTemporary,
                    onCancel = viewModel::cancelTemporary
                )
            }

            item { SectionHeader("Schedules") }
            if (schedules.isEmpty()) {
                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        EmptyState(
                            icon = Icons.Filled.Schedule,
                            title = "No schedules",
                            description = "Add a schedule, for example Strict mode every night."
                        )
                    }
                }
            } else {
                items(schedules, key = { it.schedule.id }) { item ->
                    ScheduleCard(
                        item = item,
                        profiles = profiles,
                        context = context,
                        onToggle = { viewModel.setScheduleEnabled(item.schedule.id, it) },
                        onEdit = { editing = item.schedule },
                        onDelete = { deleting = item.schedule }
                    )
                }
            }
            item {
                Button(onClick = { addingSchedule = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Add schedule")
                }
            }

            item { SectionHeader("Temporary trusted numbers") }
            item {
                Text(
                    text = "Allow a number for a limited time, for example a delivery person. " +
                        "It is removed automatically when the time is up.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            items(exceptions, key = { it.id }) { exception ->
                ExceptionCard(
                    exception = exception,
                    context = context,
                    onDelete = { viewModel.deleteException(exception.id) }
                )
            }
            item {
                Button(onClick = { addingException = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Add temporary number")
                }
            }
        }
    }

    if (addingSchedule) {
        ScheduleDialog(
            initial = null,
            profiles = profiles,
            onSave = { draft -> viewModel.saveSchedule(null, draft) },
            onDismiss = { addingSchedule = false }
        )
    }
    editing?.let { schedule ->
        ScheduleDialog(
            initial = schedule,
            profiles = profiles,
            onSave = { draft -> viewModel.saveSchedule(schedule.id, draft) },
            onDismiss = { editing = null }
        )
    }
    deleting?.let { schedule ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Delete schedule?") },
            text = { Text("\"${schedule.name}\" will be deleted. If it is running now, your previous protection settings come back.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.deleteSchedule(schedule.id)
                        deleting = null
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }
    if (addingException) {
        ExceptionDialog(
            onSave = { number, label, minutes -> viewModel.addException(number, label, minutes) },
            onDismiss = { addingException = false }
        )
    }
}

@Composable
private fun StatusCard(state: AutomationState, context: Context) {
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            if (state.activeKey == null) {
                Text("Nothing is running", style = MaterialTheme.typography.titleMedium)
                Text(
                    text = "Protection is controlled only by you right now.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            } else {
                val until = DateUtils.formatDateTime(
                    context,
                    state.activeUntilMillis,
                    DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_WEEKDAY or DateUtils.FORMAT_ABBREV_WEEKDAY
                )
                Text("Running: ${state.activeName}", style = MaterialTheme.typography.titleMedium)
                Text(
                    text = if (state.manualOverride) {
                        "You changed protection yourself, so it stays as you set it until $until."
                    } else {
                        "${modeLabel(state.activeMode)} mode is ON until $until."
                    },
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}

@Composable
private fun TemporaryCard(
    state: AutomationState,
    context: Context,
    onStart: (ProtectionMode, Int) -> Unit,
    onCancel: () -> Unit
) {
    var mode by remember { mutableStateOf(ProtectionMode.STRICT) }
    val temporary = state.temporary

    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            if (temporary != null) {
                val until = DateUtils.formatDateTime(context, temporary.untilMillis, DateUtils.FORMAT_SHOW_TIME)
                Text(
                    text = "${modeLabel(temporary.mode)} protection is ON until $until.",
                    style = MaterialTheme.typography.bodyLarge
                )
                OutlinedButton(onClick = onCancel) { Text("Stop now") }
            } else {
                Text(
                    text = "Turn protection on for a while. Afterwards it goes back to how it was.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ProtectionMode.entries.forEach { option ->
                        FilterChip(
                            selected = mode == option,
                            onClick = { mode = option },
                            label = { Text(modeLabel(option)) }
                        )
                    }
                }
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    TEMPORARY_MINUTES.forEach { (minutes, label) ->
                        OutlinedButton(onClick = { onStart(mode, minutes) }) { Text(label) }
                    }
                }
                if (mode == ProtectionMode.STRICT) {
                    Text(
                        text = "Strict mode blocks callers who are not saved contacts or trusted.",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
    }
}

@Composable
private fun ScheduleCard(
    item: ScheduleItem,
    profiles: List<ProtectionProfile>,
    context: Context,
    onToggle: (Boolean) -> Unit,
    onEdit: () -> Unit,
    onDelete: () -> Unit
) {
    val schedule = item.schedule
    val profile = profiles.firstOrNull { it.id == schedule.profileId }
    val what = if (profile != null) "Profile: ${profile.name}" else "${modeLabel(schedule.mode)} mode"
    val status = when {
        !schedule.enabled -> "Off"
        item.activeUntil != null -> "Active now until ${ScheduleDescriber.formatMinute(item.activeUntil.hour * 60 + item.activeUntil.minute)}"
        item.nextStart != null -> "Next start: ${formatMoment(context, item.nextStart)}"
        else -> "Not scheduled"
    }

    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(start = 16.dp, top = 12.dp, end = 8.dp, bottom = 4.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(schedule.name, style = MaterialTheme.typography.titleMedium)
                    Text(
                        text = "${ScheduleDescriber.days(schedule.days)}, " +
                            "${ScheduleDescriber.formatMinute(schedule.startMinute)} to " +
                            ScheduleDescriber.formatMinute(schedule.endMinute),
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Text(
                        text = "$what. $status",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Switch(
                    checked = schedule.enabled,
                    onCheckedChange = onToggle,
                    modifier = Modifier.padding(end = 8.dp)
                )
            }
            Row {
                IconButton(onClick = onEdit) {
                    Icon(Icons.Filled.Edit, contentDescription = "Edit ${schedule.name}")
                }
                IconButton(onClick = onDelete) {
                    Icon(Icons.Filled.Delete, contentDescription = "Delete ${schedule.name}")
                }
            }
        }
    }
}

@Composable
private fun ExceptionCard(exception: TemporaryException, context: Context, onDelete: () -> Unit) {
    val until = DateUtils.formatDateTime(
        context,
        exception.expiresAtMillis,
        DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_ABBREV_MONTH
    )
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier.padding(start = 16.dp, top = 8.dp, bottom = 8.dp, end = 4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(exception.title, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = "Trusted until $until",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            IconButton(onClick = onDelete) {
                Icon(Icons.Filled.Delete, contentDescription = "Remove ${exception.title}")
            }
        }
    }
}

private fun pickTime(context: Context, minute: Int, onPicked: (Int) -> Unit) {
    TimePickerDialog(
        context,
        { _, hour, min -> onPicked(hour * 60 + min) },
        minute / 60,
        minute % 60,
        true
    ).show()
}

@Composable
private fun ScheduleDialog(
    initial: Schedule?,
    profiles: List<ProtectionProfile>,
    onSave: suspend (ScheduleDraft) -> String?,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf(initial?.name.orEmpty()) }
    var days by remember { mutableStateOf(initial?.days ?: DayOfWeek.values().toSet()) }
    var start by remember { mutableStateOf(initial?.startMinute ?: (22 * 60)) }
    var end by remember { mutableStateOf(initial?.endMinute ?: (6 * 60)) }
    var mode by remember { mutableStateOf(initial?.mode ?: ProtectionMode.STRICT) }
    var profileId by remember { mutableStateOf(initial?.profileId) }
    var error by remember { mutableStateOf<String?>(null) }

    val profile = profiles.firstOrNull { it.id == profileId }
    val effectiveMode = profile?.mode ?: mode

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "Add schedule" else "Edit schedule") },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("Name (optional)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    DayOfWeek.values().forEach { day ->
                        FilterChip(
                            selected = day in days,
                            onClick = {
                                days = if (day in days) days - day else days + day
                                error = null
                            },
                            label = { Text(day.getDisplayName(TextStyle.SHORT, Locale.getDefault())) }
                        )
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    OutlinedButton(
                        onClick = { pickTime(context, start) { start = it; error = null } },
                        modifier = Modifier.weight(1f)
                    ) { Text("From ${ScheduleDescriber.formatMinute(start)}") }
                    OutlinedButton(
                        onClick = { pickTime(context, end) { end = it; error = null } },
                        modifier = Modifier.weight(1f)
                    ) { Text("To ${ScheduleDescriber.formatMinute(end)}") }
                }
                if (end <= start) {
                    Text(
                        text = "This window runs past midnight and ends the next morning.",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Text("Protection mode", style = MaterialTheme.typography.titleMedium)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ProtectionMode.entries.forEach { option ->
                        FilterChip(
                            selected = effectiveMode == option,
                            enabled = profile == null,
                            onClick = { mode = option },
                            label = { Text(modeLabel(option)) }
                        )
                    }
                }
                if (profiles.isNotEmpty()) {
                    Text("Or use a saved profile", style = MaterialTheme.typography.titleMedium)
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        FilterChip(
                            selected = profileId == null,
                            onClick = { profileId = null },
                            label = { Text("None") }
                        )
                        profiles.forEach { option ->
                            FilterChip(
                                selected = profileId == option.id,
                                onClick = { profileId = option.id },
                                label = { Text(option.name) }
                            )
                        }
                    }
                }
                if (effectiveMode == ProtectionMode.STRICT) {
                    Text(
                        text = "Strict mode blocks callers who are not saved contacts or " +
                            "trusted, while this schedule runs.",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        val problem = onSave(ScheduleDraft(name, days, start, end, mode, profileId))
                        if (problem == null) onDismiss() else error = problem
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}

@Composable
private fun ExceptionDialog(
    onSave: suspend (number: String, label: String, minutes: Int) -> SaveResult,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var number by remember { mutableStateOf("") }
    var label by remember { mutableStateOf("") }
    var minutes by remember { mutableStateOf(EXCEPTION_MINUTES[1].first) }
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
        title = { Text("Add temporary number") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                OutlinedTextField(
                    value = number,
                    onValueChange = { number = it; error = null },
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
                                Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
                            )
                        } catch (notFound: ActivityNotFoundException) {
                            error = "No contacts app was found."
                        }
                    }
                ) { Text("Choose from contacts") }
                Text("Trust it for", style = MaterialTheme.typography.titleMedium)
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    EXCEPTION_MINUTES.forEach { (value, text) ->
                        FilterChip(
                            selected = minutes == value,
                            onClick = { minutes = value },
                            label = { Text(text) }
                        )
                    }
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        when (val result = onSave(number, label, minutes)) {
                            is SaveResult.Saved -> onDismiss()
                            is SaveResult.Duplicate -> error = "Already trusted for now as ${result.existing.title}."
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

# ================================================================ TESTS
w $T/domain/automation/ScheduleCalculatorTest.kt <<'EOF'
package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.DayOfWeek
import java.time.ZoneId
import java.time.ZonedDateTime
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ScheduleCalculatorTest {

    private val zone = ZoneId.of("UTC")

    /** January 2026: the 5th is a Monday. */
    private fun at(day: Int, hour: Int, minute: Int = 0): ZonedDateTime =
        ZonedDateTime.of(2026, 1, day, hour, minute, 0, 0, zone)

    private fun schedule(
        days: Set<DayOfWeek> = DayOfWeek.values().toSet(),
        start: Int = 22 * 60,
        end: Int = 6 * 60,
        mode: ProtectionMode = ProtectionMode.STRICT,
        id: Long = 1,
        enabled: Boolean = true
    ) = Schedule(id, "Night", days, start, end, mode, null, enabled)

    @Test
    fun overnightWindow_isActiveBeforeAndAfterMidnight() {
        val night = schedule()
        assertNotNull(ScheduleCalculator.activeWindow(night, at(5, 23)))
        assertNotNull(ScheduleCalculator.activeWindow(night, at(6, 3)))
        assertNull(ScheduleCalculator.activeWindow(night, at(5, 12)))
    }

    @Test
    fun overnightWindow_endsAtTheEndTime_exactly() {
        val night = schedule()
        assertNotNull(ScheduleCalculator.activeWindow(night, at(6, 5, 59)))
        assertNull(ScheduleCalculator.activeWindow(night, at(6, 6)))
    }

    @Test
    fun overnightWindow_belongsToTheDayItStarted() {
        val mondayOnly = schedule(days = setOf(DayOfWeek.MONDAY))
        assertNotNull(ScheduleCalculator.activeWindow(mondayOnly, at(6, 3)))
        assertNull(ScheduleCalculator.activeWindow(mondayOnly, at(6, 23)))
        assertNull(ScheduleCalculator.activeWindow(mondayOnly, at(5, 3)))
    }

    @Test
    fun daytimeWindow_followsTheSelectedDays() {
        val work = schedule(
            days = setOf(DayOfWeek.MONDAY, DayOfWeek.TUESDAY, DayOfWeek.WEDNESDAY, DayOfWeek.THURSDAY, DayOfWeek.FRIDAY),
            start = 9 * 60, end = 17 * 60
        )
        assertNotNull(ScheduleCalculator.activeWindow(work, at(5, 10)))
        assertNull(ScheduleCalculator.activeWindow(work, at(10, 10)))
        assertNull(ScheduleCalculator.activeWindow(work, at(5, 17)))
    }

    @Test
    fun nextStart_skipsToTheNextSelectedDay() {
        val work = schedule(
            days = setOf(DayOfWeek.MONDAY, DayOfWeek.FRIDAY), start = 9 * 60, end = 17 * 60
        )
        assertEquals(at(9, 9), ScheduleCalculator.nextStart(work, at(5, 18)))
        assertEquals(at(12, 9), ScheduleCalculator.nextStart(work, at(9, 18)))
    }

    @Test
    fun nextStart_isStrictlyAfterNow() {
        val night = schedule()
        assertEquals(at(5, 22), ScheduleCalculator.nextStart(night, at(5, 12)))
        assertEquals(at(6, 22), ScheduleCalculator.nextStart(night, at(5, 22)))
    }

    @Test
    fun noDays_meansNoNextStart() {
        assertNull(ScheduleCalculator.nextStart(schedule(days = emptySet()), at(5, 12)))
    }

    @Test
    fun strictBeatsSmart_whenWindowsOverlap() {
        val smart = schedule(id = 1, mode = ProtectionMode.SMART)
        val strict = schedule(id = 2, mode = ProtectionMode.STRICT)
        val picked = ScheduleCalculator.pickActive(listOf(smart, strict), { it.mode }, at(5, 23))
        assertEquals(2L, picked?.first?.id)
    }

    @Test
    fun disabledSchedules_areNeverPicked() {
        val off = schedule(enabled = false)
        assertNull(ScheduleCalculator.pickActive(listOf(off), { it.mode }, at(5, 23)))
        assertNull(ScheduleCalculator.nextBoundaryMillis(listOf(off), at(5, 23)))
    }

    @Test
    fun nextBoundary_isTheWindowEndWhileActive_andTheStartOtherwise() {
        val night = schedule()
        assertEquals(at(6, 6).toInstant().toEpochMilli(), ScheduleCalculator.nextBoundaryMillis(listOf(night), at(5, 23)))
        assertEquals(at(5, 22).toInstant().toEpochMilli(), ScheduleCalculator.nextBoundaryMillis(listOf(night), at(5, 12)))
    }

    @Test
    fun validator_rejectsBrokenSchedules() {
        val ok = ScheduleDraft("", DayOfWeek.values().toSet(), 600, 700, ProtectionMode.SMART, null)
        assertNull(ScheduleValidator.validate(ok))
        assertTrue(ScheduleValidator.validate(ok.copy(days = emptySet())) != null)
        assertTrue(ScheduleValidator.validate(ok.copy(endMinute = 600)) != null)
        assertTrue(ScheduleValidator.validate(ok.copy(startMinute = -1)) != null)
        assertTrue(ScheduleValidator.validate(ok.copy(endMinute = 1_440)) != null)
    }

    @Test
    fun daysMask_roundTrips() {
        val days = setOf(DayOfWeek.MONDAY, DayOfWeek.SATURDAY, DayOfWeek.SUNDAY)
        assertEquals(days, DaysMask.decode(DaysMask.encode(days)))
        assertEquals(0b1100001, DaysMask.encode(days))
        assertFalse(DaysMask.decode(0).isNotEmpty())
    }

    @Test
    fun describer_namesCommonDaySets() {
        assertEquals("Every day", ScheduleDescriber.days(DayOfWeek.values().toSet()))
        assertEquals("Weekends", ScheduleDescriber.days(setOf(DayOfWeek.SATURDAY, DayOfWeek.SUNDAY)))
        assertEquals("22:05", ScheduleDescriber.formatMinute(22 * 60 + 5))
    }
}
EOF

w $T/domain/automation/AutomationReconcilerTest.kt <<'EOF'
package `in`.hariom.callguard.domain.automation

import `in`.hariom.callguard.domain.model.ListPriority
import `in`.hariom.callguard.domain.model.ProfileSaveResult
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.model.SmartRules
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import `in`.hariom.callguard.domain.repository.ProfileRepository
import `in`.hariom.callguard.domain.repository.ScheduleRepository
import `in`.hariom.callguard.domain.repository.TemporaryExceptionRepository
import java.time.DayOfWeek
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AutomationReconcilerTest {

    private class FakeController(var snapshot: ProtectionSnapshot) : ProtectionController {
        override suspend fun current() = snapshot
        override suspend fun apply(snapshot: ProtectionSnapshot) {
            this.snapshot = snapshot
        }
    }

    private class FakeSchedules(var list: List<Schedule>) : ScheduleRepository {
        override fun observeAll(): Flow<List<Schedule>> = flowOf(list)
        override suspend fun enabledSchedules() = list.filter { it.enabled }
        override suspend fun add(draft: ScheduleDraft) = 0L
        override suspend fun update(id: Long, draft: ScheduleDraft) = Unit
        override suspend fun setEnabled(id: Long, enabled: Boolean) {
            list = list.map { if (it.id == id) it.copy(enabled = enabled) else it }
        }
        override suspend fun delete(id: Long) {
            list = list.filterNot { it.id == id }
        }
    }

    private class FakeProfiles(private val list: List<ProtectionProfile>) : ProfileRepository {
        override fun observeAll(): Flow<List<ProtectionProfile>> = flowOf(list)
        override suspend fun save(name: String, mode: ProtectionMode, rules: SmartRules) = ProfileSaveResult.BlankName
        override suspend fun delete(id: Long) = Unit
    }

    private class FakeStates : AutomationStateRepository {
        val flow = MutableStateFlow(AutomationState())
        override val state: Flow<AutomationState> = flow
        override suspend fun get() = flow.value
        override suspend fun set(state: AutomationState) {
            flow.value = state
        }
    }

    private class FakeExceptions : TemporaryExceptionRepository {
        var cleanedAt: Long? = null
        override fun observeActive(nowMillis: Long) = flowOf(emptyList<TemporaryException>())
        override suspend fun add(rawNumber: String, label: String, durationMillis: Long) = SaveResult.InvalidNumber
        override suspend fun delete(id: Long) = Unit
        override suspend fun deleteExpired(nowMillis: Long) {
            cleanedAt = nowMillis
        }
    }

    private val zone = ZoneId.of("UTC")
    private val allDays = DayOfWeek.values().toSet()
    private val off = ProtectionSnapshot(false, ProtectionMode.SMART, SmartRules())

    /** January 2026: the 5th is a Monday. */
    private fun at(day: Int, hour: Int, minute: Int = 0): Long =
        ZonedDateTime.of(2026, 1, day, hour, minute, 0, 0, zone).toInstant().toEpochMilli()

    private fun night(
        id: Long = 1,
        mode: ProtectionMode = ProtectionMode.STRICT,
        profileId: Long? = null,
        enabled: Boolean = true
    ) = Schedule(id, "Night", allDays, 22 * 60, 6 * 60, mode, profileId, enabled)

    private class Setup(
        val controller: FakeController,
        val schedules: FakeSchedules,
        val states: FakeStates,
        val exceptions: FakeExceptions,
        val reconciler: AutomationReconciler
    )

    private fun setup(
        start: ProtectionSnapshot = off,
        schedules: List<Schedule> = listOf(night()),
        profiles: List<ProtectionProfile> = emptyList()
    ): Setup {
        val controller = FakeController(start)
        val scheduleRepo = FakeSchedules(schedules)
        val states = FakeStates()
        val exceptions = FakeExceptions()
        return Setup(
            controller, scheduleRepo, states, exceptions,
            AutomationReconciler(controller, scheduleRepo, FakeProfiles(profiles), states, exceptions)
        )
    }

    private fun Setup.run(nowMillis: Long) = runBlocking { reconciler.reconcile(nowMillis, zone) }

    @Test
    fun beforeTheWindow_nothingChanges_andTheNextBoundaryIsTheStart() {
        val s = setup()
        val result = s.run(at(5, 12))
        assertEquals(off, s.controller.snapshot)
        assertNull(s.states.flow.value.activeKey)
        assertEquals(at(5, 22), result.nextBoundaryMillis)
    }

    @Test
    fun windowStart_switchesProtectionOn_inTheScheduledMode() {
        val s = setup()
        s.run(at(5, 22, 30))
        assertEquals(true, s.controller.snapshot.enabled)
        assertEquals(ProtectionMode.STRICT, s.controller.snapshot.mode)
        assertEquals("schedule:1", s.states.flow.value.activeKey)
        assertEquals(off, s.states.flow.value.previous)
    }

    @Test
    fun windowEnd_restoresWhatTheUserHadBefore() {
        val s = setup()
        s.run(at(5, 22, 30))
        s.run(at(6, 6, 30))
        assertEquals(off, s.controller.snapshot)
        assertNull(s.states.flow.value.activeKey)
    }

    @Test
    fun windowEnd_restoresAnEarlierOnState() {
        val before = ProtectionSnapshot(true, ProtectionMode.SMART, SmartRules(blockUnknownCallers = true))
        val s = setup(start = before)
        s.run(at(5, 22, 30))
        assertEquals(ProtectionMode.STRICT, s.controller.snapshot.mode)
        s.run(at(6, 6, 30))
        assertEquals(before, s.controller.snapshot)
    }

    @Test
    fun repeatedChecks_insideTheWindow_changeNothingFurther() {
        val s = setup()
        s.run(at(5, 22, 30))
        val afterStart = s.controller.snapshot
        s.run(at(5, 23))
        s.run(at(6, 3))
        assertEquals(afterStart, s.controller.snapshot)
        assertEquals(off, s.states.flow.value.previous)
    }

    @Test
    fun manualOff_duringTheWindow_isNeverOverridden() {
        val s = setup()
        s.run(at(5, 22, 30))
        s.controller.snapshot = s.controller.snapshot.copy(enabled = false)
        s.run(at(5, 23, 30))
        assertFalse(s.controller.snapshot.enabled)
        assertTrue(s.states.flow.value.manualOverride)
        s.run(at(6, 2))
        assertFalse(s.controller.snapshot.enabled)
    }

    @Test
    fun manualChange_duringTheWindow_isKeptAtTheEnd() {
        val s = setup()
        s.run(at(5, 22, 30))
        s.controller.snapshot = s.controller.snapshot.copy(mode = ProtectionMode.SMART)
        s.run(at(5, 23))
        s.run(at(6, 6, 30))
        assertEquals(ProtectionMode.SMART, s.controller.snapshot.mode)
        assertEquals(true, s.controller.snapshot.enabled)
        assertNull(s.states.flow.value.activeKey)
    }

    @Test
    fun manualOff_beforeTheWindow_isOverriddenOnlyByTheConfiguredSchedule() {
        val s = setup(start = off)
        s.run(at(5, 12))
        assertFalse(s.controller.snapshot.enabled)
        s.run(at(5, 22, 5))
        assertTrue(s.controller.snapshot.enabled)
    }

    @Test
    fun disablingTheScheduleMidWindow_restoresThePreviousState() {
        val s = setup()
        s.run(at(5, 23))
        runBlocking { s.schedules.setEnabled(1, false) }
        s.run(at(5, 23, 5))
        assertEquals(off, s.controller.snapshot)
        assertNull(s.states.flow.value.activeKey)
    }

    @Test
    fun deletingTheScheduleMidWindow_restoresThePreviousState() {
        val s = setup()
        s.run(at(5, 23))
        runBlocking { s.schedules.delete(1) }
        s.run(at(5, 23, 5))
        assertEquals(off, s.controller.snapshot)
    }

    @Test
    fun aMissedEndTime_isStillRestoredWhenWeNextLook() {
        val s = setup()
        s.run(at(5, 23))
        // No check happened at 06:00 (for example the phone was off); we look again at noon.
        s.run(at(6, 12))
        assertEquals(off, s.controller.snapshot)
    }

    @Test
    fun aProfile_appliesItsModeAndRules_andTheyAreRestoredAtTheEnd() {
        val profileRules = SmartRules(blockUnknownCallers = true, listPriority = ListPriority.WHITELIST_FIRST)
        val profile = ProtectionProfile(7, "Quiet", ProtectionMode.SMART, profileRules, 0)
        val before = ProtectionSnapshot(false, ProtectionMode.STRICT, SmartRules())
        val s = setup(start = before, schedules = listOf(night(mode = ProtectionMode.STRICT, profileId = 7)), profiles = listOf(profile))
        s.run(at(5, 23))
        assertEquals(ProtectionMode.SMART, s.controller.snapshot.mode)
        assertEquals(profileRules, s.controller.snapshot.rules)
        s.run(at(6, 7))
        assertEquals(before, s.controller.snapshot)
    }

    @Test
    fun aDeletedProfile_fallsBackToTheScheduleMode() {
        val s = setup(schedules = listOf(night(mode = ProtectionMode.STRICT, profileId = 99)))
        s.run(at(5, 23))
        assertEquals(ProtectionMode.STRICT, s.controller.snapshot.mode)
    }

    @Test
    fun temporaryProtection_turnsOnNow_andRestoresWhenTimeIsUp() {
        val s = setup(schedules = emptyList())
        runBlocking { s.reconciler.startTemporary(ProtectionMode.STRICT, 60 * 60_000L, at(5, 12), zone) }
        assertEquals(true, s.controller.snapshot.enabled)
        assertEquals(ProtectionMode.STRICT, s.controller.snapshot.mode)
        s.run(at(5, 12, 30))
        assertEquals(true, s.controller.snapshot.enabled)
        val result = s.run(at(5, 13, 1))
        assertEquals(off, s.controller.snapshot)
        assertNull(s.states.flow.value.temporary)
        assertNull(result.nextBoundaryMillis)
    }

    @Test
    fun cancellingTemporaryProtection_restoresImmediately() {
        val s = setup(schedules = emptyList())
        runBlocking { s.reconciler.startTemporary(ProtectionMode.SMART, 60 * 60_000L, at(5, 12), zone) }
        runBlocking { s.reconciler.cancelTemporary(at(5, 12, 10), zone) }
        assertEquals(off, s.controller.snapshot)
    }

    @Test
    fun expiredTemporaryExceptions_areCleanedUp() {
        val s = setup()
        s.run(at(5, 12))
        assertNotNull(s.exceptions.cleanedAt)
    }
}
EOF

echo
echo "Phase 7 files created. Next: commit, push and watch the build."
