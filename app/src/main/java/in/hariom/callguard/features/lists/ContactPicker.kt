package `in`.hariom.callguard.features.lists

import android.content.Context
import android.net.Uri
import android.provider.ContactsContract

class PickedContact(val name: String?, val number: String?)

/**
 * Reads the contact the user chose in Android's own picker. The picker grants temporary
 * access to just that one entry, so no Contacts permission is needed for this.
 */
fun readPickedContact(context: Context, uri: Uri): PickedContact? = try {
    context.contentResolver.query(
        uri,
        arrayOf(
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
            ContactsContract.CommonDataKinds.Phone.NUMBER
        ),
        null,
        null,
        null
    )?.use { cursor ->
        if (cursor.moveToFirst()) PickedContact(cursor.getString(0), cursor.getString(1)) else null
    }
} catch (error: SecurityException) {
    null
}
