package `in`.hariom.callguard.features.update

import android.content.Context
import android.content.Intent
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.data.update.ApkInstaller
import `in`.hariom.callguard.domain.repository.UpdateRepository
import `in`.hariom.callguard.domain.update.AppUpdateInfo
import `in`.hariom.callguard.domain.update.UpdateCheckResult
import java.io.File
import javax.inject.Inject
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

@HiltViewModel
class UpdateViewModel @Inject constructor(
    @ApplicationContext context: Context,
    private val repository: UpdateRepository,
    private val installer: ApkInstaller
) : ViewModel() {

    private val packageInfo = context.packageManager.getPackageInfo(context.packageName, 0)
    val installedVersionCode: Long = packageInfo.longVersionCode
    val installedVersionName: String = packageInfo.versionName ?: "Unknown"

    private val _state = MutableStateFlow<UpdateUiState>(UpdateUiState.Idle)
    val state: StateFlow<UpdateUiState> = _state.asStateFlow()

    private var job: Job? = null

    fun check() {
        if (_state.value is UpdateUiState.Checking || _state.value is UpdateUiState.Downloading) return
        job = viewModelScope.launch {
            _state.value = UpdateUiState.Checking
            _state.value = when (val result = repository.check(installedVersionCode)) {
                UpdateCheckResult.UpToDate -> UpdateUiState.UpToDate
                is UpdateCheckResult.Available -> UpdateUiState.Available(result.info)
                is UpdateCheckResult.Failed -> UpdateUiState.Error(result.message)
            }
        }
    }

    fun download(info: AppUpdateInfo) {
        if (_state.value is UpdateUiState.Downloading) return
        job = viewModelScope.launch {
            _state.value = UpdateUiState.Downloading(info, 0f)
            try {
                val apk = repository.download(info) { progress ->
                    _state.value = UpdateUiState.Downloading(info, progress)
                }
                _state.value = UpdateUiState.ReadyToInstall(info, apk)
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                _state.value = UpdateUiState.Error(error.message ?: "The download failed.")
            }
        }
    }

    fun cancelDownload() {
        val current = _state.value
        job?.cancel()
        if (current is UpdateUiState.Downloading) _state.value = UpdateUiState.Available(current.info)
    }

    fun onInstallerUnavailable() {
        _state.value = UpdateUiState.Error("No installer app was found on this device.")
    }

    fun canInstall(): Boolean = installer.canInstall()

    fun unknownSourcesIntent(): Intent = installer.unknownSourcesIntent()

    fun installIntent(apk: File): Intent = installer.installIntent(apk)
}
