package `in`.hariom.callguard.data.update

import android.content.Context
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.domain.repository.UpdateRepository
import `in`.hariom.callguard.domain.update.AppUpdateInfo
import `in`.hariom.callguard.domain.update.UpdateCheckResult
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext

/**
 * Talks only to github.com, only when the user asks. No personal data is sent: the
 * requests carry nothing but a generic User-Agent.
 */
@Singleton
class UpdateRepositoryImpl @Inject constructor(
    @ApplicationContext private val context: Context
) : UpdateRepository {

    override suspend fun check(installedVersionCode: Long): UpdateCheckResult =
        withContext(Dispatchers.IO) {
            try {
                val body = readText(UpdateConfig.MANIFEST_URL)
                val info = UpdateManifestParser.parse(body)
                    ?: return@withContext UpdateCheckResult.Failed("The update information is not valid.")
                if (info.isNewerThan(installedVersionCode)) {
                    UpdateCheckResult.Available(info)
                } else {
                    UpdateCheckResult.UpToDate
                }
            } catch (error: CancellationException) {
                throw error
            } catch (error: FileNotFoundException) {
                UpdateCheckResult.Failed("No update has been published yet.")
            } catch (error: IOException) {
                UpdateCheckResult.Failed("Could not reach GitHub. Check your internet connection.")
            } catch (error: Exception) {
                UpdateCheckResult.Failed("The update check failed.")
            }
        }

    override suspend fun download(info: AppUpdateInfo, onProgress: (Float) -> Unit): File =
        withContext(Dispatchers.IO) {
            val directory = File(context.cacheDir, "updates").apply { mkdirs() }
            directory.listFiles()?.forEach { it.delete() }
            val target = File(directory, "update.apk")

            val connection = open(info.apkUrl)
            try {
                requireOk(connection)
                val total = connection.contentLengthLong
                val digest = MessageDigest.getInstance("SHA-256")

                connection.inputStream.use { input ->
                    target.outputStream().use { output ->
                        val buffer = ByteArray(64 * 1024)
                        var done = 0L
                        while (true) {
                            ensureActive()
                            val read = input.read(buffer)
                            if (read < 0) break
                            output.write(buffer, 0, read)
                            digest.update(buffer, 0, read)
                            done += read
                            if (total > 0) onProgress((done.toFloat() / total).coerceIn(0f, 1f))
                        }
                    }
                }

                val actual = digest.digest().joinToString("") { "%02x".format(it) }
                if (!actual.equals(info.sha256, ignoreCase = true)) {
                    throw IOException("The downloaded file is damaged. Please try again.")
                }
                target
            } catch (error: Exception) {
                target.delete()
                throw error
            } finally {
                connection.disconnect()
            }
        }

    private fun readText(url: String): String {
        val connection = open(url)
        try {
            requireOk(connection)
            if (connection.contentLengthLong > UpdateConfig.MAX_MANIFEST_BYTES) {
                throw IOException("Update information is unexpectedly large.")
            }
            return connection.inputStream.bufferedReader().use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }

    private fun open(url: String): HttpURLConnection {
        require(url.startsWith("https://")) { "Only HTTPS is allowed." }
        return (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 15_000
            readTimeout = 30_000
            instanceFollowRedirects = true
            setRequestProperty("User-Agent", "HCC-CALLGUARD-Updater")
        }
    }

    private fun requireOk(connection: HttpURLConnection) {
        when (val code = connection.responseCode) {
            HttpURLConnection.HTTP_OK -> Unit
            HttpURLConnection.HTTP_NOT_FOUND -> throw FileNotFoundException()
            else -> throw IOException("HTTP $code")
        }
    }
}
