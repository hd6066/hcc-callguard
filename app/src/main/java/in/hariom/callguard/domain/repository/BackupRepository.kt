package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.backup.BackupData
import `in`.hariom.callguard.domain.backup.BackupSettings
import `in`.hariom.callguard.domain.backup.RestorePlan

data class RestoreResult(val added: Int, val skippedDuplicates: Int, val removed: Int)

interface BackupRepository {
    /** Everything that goes into a backup, as it is right now. */
    suspend fun snapshot(): BackupData

    /**
     * Applies a plan the user has already seen and confirmed. The lists are changed in one
     * database transaction, so a failure leaves them as they were. [settings] is applied
     * only when it is not null.
     */
    suspend fun apply(plan: RestorePlan, settings: BackupSettings?): RestoreResult
}
