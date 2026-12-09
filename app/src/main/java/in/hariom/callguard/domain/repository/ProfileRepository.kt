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
