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
