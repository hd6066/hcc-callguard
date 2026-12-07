package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.update.AppUpdateInfo
import `in`.hariom.callguard.domain.update.UpdateCheckResult
import java.io.File

interface UpdateRepository {
    suspend fun check(installedVersionCode: Long): UpdateCheckResult

    /** Downloads the APK and verifies its SHA-256. Throws if the file is damaged. */
    suspend fun download(info: AppUpdateInfo, onProgress: (Float) -> Unit): File
}
