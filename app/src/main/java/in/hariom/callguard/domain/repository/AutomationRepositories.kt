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
