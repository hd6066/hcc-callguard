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
