package `in`.hariom.callguard.data.backup

import android.content.Context
import android.net.Uri
import dagger.hilt.android.qualifiers.ApplicationContext
import java.io.ByteArrayOutputStream
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

sealed interface ReadResult {
    data class Text(val value: String) : ReadResult
    data object TooLarge : ReadResult
    data class Failed(val message: String) : ReadResult
}

/** Reads and writes only the file the user picked in Android's file picker. */
@Singleton
class BackupFileManager @Inject constructor(
    @ApplicationContext private val context: Context
) {

    suspend fun writeText(uri: Uri, text: String): Boolean = withContext(Dispatchers.IO) {
        try {
            val stream = context.contentResolver.openOutputStream(uri, "wt")
                ?: return@withContext false
            stream.bufferedWriter(Charsets.UTF_8).use { it.write(text) }
            true
        } catch (error: IOException) {
            false
        } catch (error: SecurityException) {
            false
        }
    }

    suspend fun readText(uri: Uri, maxBytes: Int): ReadResult = withContext(Dispatchers.IO) {
        try {
            val stream = context.contentResolver.openInputStream(uri)
                ?: return@withContext ReadResult.Failed("The file could not be opened.")
            stream.use { input ->
                val out = ByteArrayOutputStream()
                val buffer = ByteArray(16 * 1024)
                var total = 0
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > maxBytes) return@withContext ReadResult.TooLarge
                    out.write(buffer, 0, read)
                }
                ReadResult.Text(out.toString(Charsets.UTF_8.name()))
            }
        } catch (error: IOException) {
            ReadResult.Failed("The file could not be read.")
        } catch (error: SecurityException) {
            ReadResult.Failed("Android did not allow reading this file.")
        }
    }
}
