package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class AccentColorTest {

    @Test
    fun fromName_returnsMatchingAccent() {
        assertEquals(AccentColor.PURPLE, AccentColor.fromName("PURPLE"))
        assertEquals(AccentColor.TEAL, AccentColor.fromName("TEAL"))
    }

    @Test
    fun fromName_invalidFallsBackToBlue() {
        assertEquals(AccentColor.BLUE, AccentColor.fromName(null))
        assertEquals(AccentColor.BLUE, AccentColor.fromName("PINK"))
    }
}
