package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.security.SecuritySettings
import kotlinx.coroutines.flow.Flow

interface SecurityRepository {
    val settings: Flow<SecuritySettings>
    suspend fun setLockEnabled(enabled: Boolean)
    suspend fun setBiometricEnabled(enabled: Boolean)
    suspend fun setAutoLockSeconds(seconds: Int)
    suspend fun setHideInRecents(enabled: Boolean)
}
