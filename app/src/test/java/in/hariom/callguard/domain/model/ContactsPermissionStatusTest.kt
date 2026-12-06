package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ContactsPermissionStatusTest {

    @Test
    fun granted_winsOverEverythingElse() {
        assertEquals(
            ContactsPermissionStatus.GRANTED,
            ContactsPermissionStatus.resolve(granted = true, requestedBefore = false, shouldShowRationale = false)
        )
        assertEquals(
            ContactsPermissionStatus.GRANTED,
            ContactsPermissionStatus.resolve(granted = true, requestedBefore = true, shouldShowRationale = true)
        )
    }

    @Test
    fun neverAsked_isNotRequested() {
        assertEquals(
            ContactsPermissionStatus.NOT_REQUESTED,
            ContactsPermissionStatus.resolve(granted = false, requestedBefore = false, shouldShowRationale = false)
        )
    }

    @Test
    fun deniedOnce_canAskAgain() {
        assertEquals(
            ContactsPermissionStatus.DENIED,
            ContactsPermissionStatus.resolve(granted = false, requestedBefore = true, shouldShowRationale = true)
        )
    }

    @Test
    fun deniedWithoutRationale_isPermanentlyDenied() {
        assertEquals(
            ContactsPermissionStatus.PERMANENTLY_DENIED,
            ContactsPermissionStatus.resolve(granted = false, requestedBefore = true, shouldShowRationale = false)
        )
    }
}
