package `in`.hariom.callguard.features.update

import `in`.hariom.callguard.domain.update.AppUpdateInfo
import java.io.File

sealed interface UpdateUiState {
    data object Idle : UpdateUiState
    data object Checking : UpdateUiState
    data object UpToDate : UpdateUiState
    data class Available(val info: AppUpdateInfo) : UpdateUiState
    data class Downloading(val info: AppUpdateInfo, val progress: Float) : UpdateUiState
    data class ReadyToInstall(val info: AppUpdateInfo, val apk: File) : UpdateUiState
    data class Error(val message: String) : UpdateUiState
}
