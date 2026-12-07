package `in`.hariom.callguard.domain.number

import `in`.hariom.callguard.domain.model.NormalizedNumber
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PhoneNumberNormalizerTest {

    private fun valid(raw: String): NormalizedNumber.Valid =
        PhoneNumberNormalizer.normalize(raw) as NormalizedNumber.Valid

    @Test
    fun formattedInternationalNumber_isCleaned() {
        val number = valid("+91 98765-43210")
        assertEquals("919876543210", number.digits)
        assertTrue(number.hasPlus)
        assertEquals("+919876543210", number.canonical)
    }

    @Test
    fun nationalNumber_keepsNoPlus() {
        val number = valid("(987) 654 3210")
        assertEquals("9876543210", number.digits)
        assertFalse(number.hasPlus)
    }

    @Test
    fun doubleZeroPrefix_becomesInternational() {
        val number = valid("0091 9876543210")
        assertEquals("919876543210", number.digits)
        assertTrue(number.hasPlus)
    }

    @Test
    fun missingValues_areHidden() {
        assertEquals(NormalizedNumber.Hidden, PhoneNumberNormalizer.normalize(null))
        assertEquals(NormalizedNumber.Hidden, PhoneNumberNormalizer.normalize(""))
        assertEquals(NormalizedNumber.Hidden, PhoneNumberNormalizer.normalize("   "))
    }

    @Test
    fun nonNumbers_areInvalid() {
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("abc123"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("12"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("1234567890123456"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("+91+98765"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("*67123456"))
        assertEquals(NormalizedNumber.Invalid, PhoneNumberNormalizer.normalize("00"))
    }

    @Test
    fun internationalNumbers_mustMatchExactly() {
        assertTrue(PhoneNumberNormalizer.areSameNumber(valid("+919876543210"), valid("0091 98765 43210")))
        assertFalse(PhoneNumberNormalizer.areSameNumber(valid("+919876543210"), valid("+449876543210")))
    }

    @Test
    fun nationalNumber_matchesInternationalSuffix() {
        assertTrue(PhoneNumberNormalizer.areSameNumber(valid("9876543210"), valid("+919876543210")))
        assertTrue(PhoneNumberNormalizer.areSameNumber(valid("09876543210"), valid("+919876543210")))
    }

    @Test
    fun shortNationalNumber_doesNotMatchLongInternational() {
        assertFalse(PhoneNumberNormalizer.areSameNumber(valid("543210"), valid("+919876543210")))
    }

    @Test
    fun twoNationalNumbers_matchOnlyWhenEqual() {
        assertTrue(PhoneNumberNormalizer.areSameNumber(valid("09876543210"), valid("9876543210")))
        assertFalse(PhoneNumberNormalizer.areSameNumber(valid("919876543210"), valid("9876543210")))
    }

    @Test
    fun matchKey_isLastSevenDigits() {
        assertEquals("6543210", valid("+919876543210").matchKey)
        assertEquals("6543210", valid("9876543210").matchKey)
        assertEquals("112", valid("112").matchKey)
    }
}
