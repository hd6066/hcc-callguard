package `in`.hariom.callguard.data.privacy

import android.content.Context
import androidx.core.app.NotificationManagerCompat
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.work.WorkManager
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.database.CallGuardDatabase
import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.dao.ProfileDao
import `in`.hariom.callguard.database.dao.ScheduleDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.domain.backup.BackupSerializer
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.repository.BackupRepository
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.DataCounts
import `in`.hariom.callguard.domain.repository.DataManagementRepository
import `in`.hariom.callguard.domain.repository.SecurityRepository
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.WhatsAppSettingsRepository
import `in`.hariom.callguard.security.AndroidKeystorePepper
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject

@Singleton
class DataManagementRepositoryImpl @Inject constructor(
    @ApplicationContext private val context: Context,
    private val database: CallGuardDatabase,
    private val dataStore: DataStore<Preferences>,
    private val trustedDao: TrustedNumberDao,
    private val blockedDao: BlockedNumberDao,
    private val firewallDao: FirewallRuleDao,
    private val scheduleDao: ScheduleDao,
    private val profileDao: ProfileDao,
    private val blockedCalls: BlockedCallRepository,
    private val backups: BackupRepository,
    private val settings: SettingsRepository,
    private val whatsApp: WhatsAppSettingsRepository,
    private val security: SecurityRepository,
    private val pepper: AndroidKeystorePepper
) : DataManagementRepository {

    override fun observeCounts(): Flow<DataCounts> = combine(
        listOf(
            trustedDao.observeCount(),
            blockedDao.observeAll().map { it.size },
            firewallDao.observeAll().map { it.size },
            scheduleDao.observeAll().map { it.size },
            profileDao.observeAll().map { it.size },
            blockedCalls.observeTotalCount()
        )
    ) { values ->
        DataCounts(values[0], values[1], values[2], values[3], values[4], values[5])
    }

    override suspend fun exportPersonalData(): String {
        val now = System.currentTimeMillis()
        val version = runCatching {
            context.packageManager.getPackageInfo(context.packageName, 0).versionName
        }.getOrNull() ?: "unknown"

        // The same file format as a backup, so it can also be restored, plus the history and preferences.
        val root = JSONObject(BackupSerializer.toJson(backups.snapshot(), now, version))
        root.put("exportKind", "personal-data")

        val history = JSONArray()
        blockedCalls.getFiltered(BlockedCallFilter()).forEach { call ->
            history.put(
                JSONObject()
                    .put("timestamp", call.timestampMillis)
                    .put("number", call.number ?: JSONObject.NULL)
                    .put("contactName", call.contactName ?: JSONObject.NULL)
                    .put("reason", call.reason.name)
                    .put("mode", call.mode.name)
                    .put("ruleId", call.ruleId ?: JSONObject.NULL)
                    .put("ruleLabel", call.ruleLabel ?: JSONObject.NULL)
            )
        }
        root.put("blockedCalls", history)

        val whatsAppSettings = whatsApp.get()
        val securitySettings = security.settings.first()
        root.put(
            "preferences",
            JSONObject()
                .put("themeMode", settings.themeMode.first().name)
                .put("accentColor", settings.accentColor.first().name)
                .put("protectionEnabled", settings.protectionEnabled.first())
                .put(
                    "whatsApp",
                    JSONObject()
                        .put("enabled", whatsAppSettings.enabled)
                        .put("hideMessages", whatsAppSettings.hideMessages)
                        .put("declineCalls", whatsAppSettings.declineCalls)
                        .put("declineKeywords", whatsAppSettings.declineKeywords)
                )
                .put(
                    "security",
                    JSONObject()
                        .put("lockEnabled", securitySettings.lockEnabled)
                        .put("biometricEnabled", securitySettings.biometricEnabled)
                        .put("autoLockSeconds", securitySettings.autoLockSeconds)
                        .put("hideInRecents", securitySettings.hideInRecents)
                )
        )
        return root.toString(2)
    }

    override suspend fun clearHistory() {
        blockedCalls.clearAll()
    }

    override suspend fun deleteEverything() {
        withContext(Dispatchers.IO) { database.clearAllTables() }
        dataStore.edit { it.clear() }
        WorkManager.getInstance(context).cancelAllWork()
        NotificationManagerCompat.from(context).cancelAll()
        pepper.deleteKey()
    }
}
