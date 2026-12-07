package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.ProtectionState

interface ProtectionStateRepository {
    /** Reads the current settings. Fast: backed by cached local preferences. */
    suspend fun get(): ProtectionState

    suspend fun setPauseNotified(notified: Boolean)
}
