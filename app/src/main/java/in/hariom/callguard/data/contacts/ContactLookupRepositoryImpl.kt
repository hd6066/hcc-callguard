package `in`.hariom.callguard.data.contacts

import android.content.Context
import android.net.Uri
import android.provider.ContactsContract
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.repository.ContactLookupRepository
import `in`.hariom.callguard.domain.repository.ContactLookupResult
import `in`.hariom.callguard.permissions.PermissionChecker
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Uses Android's own phone lookup, which understands formatting and country prefixes.
 * Several contacts with the same number, or several numbers on one contact, are fine:
 * any match means the caller is saved. Nothing is cached or uploaded.
 */
@Singleton
class ContactLookupRepositoryImpl @Inject constructor(
    @ApplicationContext private val context: Context,
    private val permissions: PermissionChecker
) : ContactLookupRepository {

    override suspend fun lookup(number: NormalizedNumber.Valid): ContactLookupResult =
        withContext(Dispatchers.IO) {
            if (!permissions.isContactsGranted()) return@withContext ContactLookupResult.PermissionMissing
            try {
                val uri = Uri.withAppendedPath(
                    ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
                    Uri.encode(number.canonical)
                )
                val cursor = context.contentResolver.query(
                    uri,
                    arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME),
                    null,
                    null,
                    null
                ) ?: return@withContext ContactLookupResult.Failed

                cursor.use {
                    if (it.moveToFirst()) {
                        ContactLookupResult.Saved(it.getString(0))
                    } else {
                        ContactLookupResult.NotSaved
                    }
                }
            } catch (error: CancellationException) {
                throw error
            } catch (error: SecurityException) {
                ContactLookupResult.PermissionMissing
            } catch (error: Exception) {
                ContactLookupResult.Failed
            }
        }
}
