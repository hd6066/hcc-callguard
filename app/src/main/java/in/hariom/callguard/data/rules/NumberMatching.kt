package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer

/** Exact comparison of a stored number with another one, using the conservative matcher. */
internal fun sameNumber(stored: String, other: NormalizedNumber.Valid): Boolean {
    val storedNumber = PhoneNumberNormalizer.normalize(stored) as? NormalizedNumber.Valid
        ?: return false
    return PhoneNumberNormalizer.areSameNumber(storedNumber, other)
}
