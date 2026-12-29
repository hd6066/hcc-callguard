package `in`.hariom.callguard.domain.repository

import kotlinx.coroutines.flow.Flow

data class DataCounts(
    val whitelist: Int = 0,
    val blacklist: Int = 0,
    val firewallRules: Int = 0,
    val schedules: Int = 0,
    val profiles: Int = 0,
    val history: Int = 0
)

interface DataManagementRepository {
    fun observeCounts(): Flow<DataCounts>

    /** Everything stored about the user, as JSON text. Contains no PIN data. */
    suspend fun exportPersonalData(): String

    suspend fun clearHistory()

    /** Deletes every list, rule, schedule, profile, the history and all settings, including the PIN. */
    suspend fun deleteEverything()
}
