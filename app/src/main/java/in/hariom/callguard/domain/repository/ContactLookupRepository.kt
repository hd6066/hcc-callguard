package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.NormalizedNumber

sealed interface ContactLookupResult {
    data class Saved(val displayName: String?) : ContactLookupResult
    data object NotSaved : ContactLookupResult
    data object PermissionMissing : ContactLookupResult
    data object Failed : ContactLookupResult
}

interface ContactLookupRepository {
    suspend fun lookup(number: NormalizedNumber.Valid): ContactLookupResult
}
