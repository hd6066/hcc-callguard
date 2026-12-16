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
