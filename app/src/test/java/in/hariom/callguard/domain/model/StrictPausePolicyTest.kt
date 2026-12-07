package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StrictPausePolicyTest {

    private fun readiness(contacts: ContactsPermissionStatus, role: ScreeningRoleStatus) =
        ProtectionReadiness(contacts, role)

    @Test
    fun strictOn_roleHeld_contactsMissing_isPaused() {
        assertTrue(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = true,
                mode = ProtectionMode.STRICT,
                readiness = readiness(ContactsPermissionStatus.PERMANENTLY_DENIED, ScreeningRoleStatus.HELD)
            )
        )
    }

    @Test
    fun contactsGranted_isNotPaused() {
        assertFalse(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = true,
                mode = ProtectionMode.STRICT,
                readiness = readiness(ContactsPermissionStatus.GRANTED, ScreeningRoleStatus.HELD)
            )
        )
    }

    @Test
    fun smartMode_isNeverPausedByContacts() {
        assertFalse(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = true,
                mode = ProtectionMode.SMART,
                readiness = readiness(ContactsPermissionStatus.DENIED, ScreeningRoleStatus.HELD)
            )
        )
    }

    @Test
    fun protectionOff_orRoleMissing_isNotPaused() {
        assertFalse(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = false,
                mode = ProtectionMode.STRICT,
                readiness = readiness(ContactsPermissionStatus.DENIED, ScreeningRoleStatus.HELD)
            )
        )
        assertFalse(
            StrictModePolicy.isPausedByMissingContacts(
                enabled = true,
                mode = ProtectionMode.STRICT,
                readiness = readiness(ContactsPermissionStatus.DENIED, ScreeningRoleStatus.NOT_HELD)
            )
        )
    }
}
