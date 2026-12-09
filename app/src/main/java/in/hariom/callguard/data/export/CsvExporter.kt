package `in`.hariom.callguard.data.export

import android.content.Context
import android.net.Uri
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.domain.export.BlockedCallCsv
import `in`.hariom.callguard.domain.model.BlockedCall
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Writes a CSV to a location the user chose in Android's file picker. No permission needed. */
@Singleton
class CsvExporter @Inject constructor(
    @ApplicationContext private val context: Context
) {

    suspend fun write(uri: Uri, calls: List<BlockedCall>): Boolean = withContext(Dispatchers.IO) {
        try {
            val stream = context.contentResolver.openOutputStream(uri, "wt")
                ?: return@withContext false
            stream.bufferedWriter(Charsets.UTF_8).use { writer ->
                writer.write(BlockedCallCsv.build(calls))
            }
            true
        } catch (error: IOException) {
            false
        } catch (error: SecurityException) {
            false
        }
    }
}
