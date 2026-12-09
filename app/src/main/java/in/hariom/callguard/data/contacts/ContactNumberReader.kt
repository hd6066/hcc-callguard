package `in`.hariom.callguard.data.contacts

import android.content.Context
import android.provider.ContactsContract
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.permissions.PermissionChecker
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Reads saved numbers on the device so a rule's impact can be counted. The numbers are used
 * in memory for that one count and are never stored or sent anywhere.
 */
@Singleton
class ContactNumberReader @Inject constructor(
    @ApplicationContext private val context: Context,
    private val permissions: PermissionChecker
) {

    /** Null when Contacts access is missing. */
    suspend fun readNumbers(limit: Int = 5_000): List<String>? = withContext(Dispatchers.IO) {
        if (!permissions.isContactsGranted()) return@withContext null
        try {
            val numbers = ArrayList<String>()
            context.contentResolver.query(
                ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                arrayOf(ContactsContract.CommonDataKinds.Phone.NUMBER),
                null,
                null,
                null
            )?.use { cursor ->
                while (cursor.moveToNext() && numbers.size < limit) {
                    cursor.getString(0)?.let { numbers.add(it) }
                }
            }
            numbers
        } catch (error: SecurityException) {
            null
        }
    }
}
