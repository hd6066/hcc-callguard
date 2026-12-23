package `in`.hariom.callguard.features.backup

import android.content.Context
import android.net.Uri
import androidx.lifecycle.ViewModel
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.data.backup.BackupFileManager
import `in`.hariom.callguard.data.backup.ReadResult
import `in`.hariom.callguard.data.export.CsvExporter
import `in`.hariom.callguard.domain.backup.BackupData
import `in`.hariom.callguard.domain.backup.BackupMeta
import `in`.hariom.callguard.domain.backup.BackupParseResult
import `in`.hariom.callguard.domain.backup.BackupParser
import `in`.hariom.callguard.domain.backup.BackupSerializer
import `in`.hariom.callguard.domain.backup.RestoreMode
import `in`.hariom.callguard.domain.backup.RestorePlan
import `in`.hariom.callguard.domain.backup.RestorePlanner
import `in`.hariom.callguard.domain.model.BlockedCallFilter
import `in`.hariom.callguard.domain.repository.BackupRepository
import `in`.hariom.callguard.domain.repository.BlockedCallRepository
import `in`.hariom.callguard.domain.repository.RestoreResult
import `in`.hariom.callguard.workers.AutomationScheduler
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

/** What the user is looking at before anything is restored. Nothing here has changed any data. */
data class RestorePreview(
    val meta: BackupMeta?,
    val incoming: BackupData,
    val current: BackupData,
    val problems: List<String>,
    val mode: RestoreMode,
    val restoreSettings: Boolean,
    val plan: RestorePlan
)

data class BackupUiState(
    val busy: Boolean = false,
    val preview: RestorePreview? = null
)

@HiltViewModel
class BackupViewModel @Inject constructor(
    @ApplicationContext context: Context,
    private val backups: BackupRepository,
    private val files: BackupFileManager,
    private val blockedCalls: BlockedCallRepository,
    private val csvExporter: CsvExporter,
    private val automation: AutomationScheduler
) : ViewModel() {

    private val _state = MutableStateFlow(BackupUiState())
    val state: StateFlow<BackupUiState> = _state.asStateFlow()

    private val appVersion: String =
        runCatching { context.packageManager.getPackageInfo(context.packageName, 0).versionName }
            .getOrNull() ?: "unknown"

    suspend fun exportBackup(uri: Uri): Boolean = busy {
        val json = BackupSerializer.toJson(backups.snapshot(), System.currentTimeMillis(), appVersion)
        files.writeText(uri, json)
    }

    suspend fun exportHistory(uri: Uri): Boolean = busy {
        csvExporter.write(uri, blockedCalls.getFiltered(BlockedCallFilter()))
    }

    /** Reads and checks a file. Returns a message when it cannot be used, or null when a preview is ready. */
    suspend fun loadBackup(uri: Uri): String? = busy {
        when (val read = files.readText(uri, MAX_FILE_BYTES)) {
            ReadResult.TooLarge -> "This file is too large to be a backup (over 5 MB)."
            is ReadResult.Failed -> read.message
            is ReadResult.Text -> when (val parsed = BackupParser.parse(read.value)) {
                is BackupParseResult.Failure -> parsed.message
                is BackupParseResult.Success -> {
                    val current = backups.snapshot()
                    _state.update {
                        it.copy(preview = buildPreview(parsed.data, current, parsed.problems, RestoreMode.MERGE, false))
                    }
                    null
                }
            }
        }
    }

    fun setMode(mode: RestoreMode) = updatePreview { it.copy(mode = mode) }

    fun setRestoreSettings(restore: Boolean) = updatePreview { it.copy(restoreSettings = restore) }

    fun dismissPreview() {
        _state.update { it.copy(preview = null) }
    }

    /** Applies the previewed plan. Only called after the user has confirmed. */
    suspend fun restore(): RestoreResult? {
        val preview = _state.value.preview ?: return null
        return busy {
            val settings = if (preview.restoreSettings) preview.incoming.settings else null
            val result = backups.apply(preview.plan, settings)
            automation.requestReconcile()
            _state.update { it.copy(preview = null) }
            result
        }
    }

    private fun updatePreview(change: (RestorePreview) -> RestorePreview) {
        _state.update { state ->
            val preview = state.preview ?: return@update state
            val changed = change(preview)
            state.copy(
                preview = buildPreview(
                    changed.incoming, changed.current, changed.problems, changed.mode, changed.restoreSettings
                )
            )
        }
    }

    private fun buildPreview(
        incoming: BackupData,
        current: BackupData,
        problems: List<String>,
        mode: RestoreMode,
        restoreSettings: Boolean
    ) = RestorePreview(
        meta = incoming.meta,
        incoming = incoming,
        current = current,
        problems = problems,
        mode = mode,
        restoreSettings = restoreSettings && !incoming.settings.isEmpty,
        plan = RestorePlanner.plan(incoming, current, mode)
    )

    private suspend fun <T> busy(block: suspend () -> T): T {
        _state.update { it.copy(busy = true) }
        try {
            return block()
        } finally {
            _state.update { it.copy(busy = false) }
        }
    }

    private companion object {
        const val MAX_FILE_BYTES = 5 * 1024 * 1024
    }
}
