package `in`.hariom.callguard.domain.update

data class AppUpdateInfo(
    val versionCode: Long,
    val versionName: String,
    val apkUrl: String,
    val sha256: String,
    val notes: String
) {
    fun isNewerThan(installedVersionCode: Long): Boolean = versionCode > installedVersionCode
}

sealed interface UpdateCheckResult {
    data object UpToDate : UpdateCheckResult
    data class Available(val info: AppUpdateInfo) : UpdateCheckResult
    data class Failed(val message: String) : UpdateCheckResult
}
