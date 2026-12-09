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
