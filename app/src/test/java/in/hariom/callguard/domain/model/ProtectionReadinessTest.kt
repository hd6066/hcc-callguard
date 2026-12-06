package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ProtectionReadinessTest {

    @Test
    fun roleAndContacts_isReady() {
        val readiness = ProtectionReadiness(ContactsPermissionStatus.GRANTED, ScreeningRoleStatus.HELD)
        assertEquals(ReadinessLevel.READY, readiness.level)
    }

    @Test
    fun roleWithoutContacts_needsAttention() {
        ContactsPermissionStatus.entries
            .filter { it != ContactsPermissionStatus.GRANTED }
            .forEach { contacts ->
                val readiness = ProtectionReadiness(contacts, ScreeningRoleStatus.HELD)
                assertEquals(ReadinessLevel.ATTENTION, readiness.level)
            }
    }

    @Test
    fun withoutRole_isNeverReady_evenWithContacts() {
        val notHeld = ProtectionReadiness(ContactsPermissionStatus.GRANTED, ScreeningRoleStatus.NOT_HELD)
        val unavailable = ProtectionReadiness(ContactsPermissionStatus.GRANTED, ScreeningRoleStatus.UNAVAILABLE)
        assertEquals(ReadinessLevel.NOT_READY, notHeld.level)
        assertEquals(ReadinessLevel.NOT_READY, unavailable.level)
    }
}
