package `in`.hariom.callguard.domain.number

import `in`.hariom.callguard.domain.model.NormalizedNumber

object PhoneNumberNormalizer {

    private const val MIN_DIGITS = 3
    private const val MAX_DIGITS = 15
    private const val MIN_SUFFIX_MATCH_DIGITS = 7

    private val IGNORED_CHARS: Set<Char> = setOf(
        '-', '.', '(', ')', '/',
        '\u200E', '\u200F',
        '\u202A', '\u202B', '\u202C', '\u202D', '\u202E',
        '\u2066', '\u2067', '\u2068', '\u2069'
    )

    fun normalize(raw: String?): NormalizedNumber {
        if (raw == null) return NormalizedNumber.Hidden
        val cleaned = raw.filterNot { it.isWhitespace() || it in IGNORED_CHARS }
        if (cleaned.isEmpty()) return NormalizedNumber.Hidden

        var hasPlus = cleaned.startsWith("+")
        var body = if (hasPlus) cleaned.substring(1) else cleaned
        if (!hasPlus && body.startsWith("00") && body.length > 2) {
            hasPlus = true
            body = body.substring(2)
        }

        if (body.isEmpty() || !body.all { it in '0'..'9' }) return NormalizedNumber.Invalid
        if (body.length !in MIN_DIGITS..MAX_DIGITS) return NormalizedNumber.Invalid
        return NormalizedNumber.Valid(digits = body, hasPlus = hasPlus)
    }

    /**
     * Conservative comparison:
     * - two international numbers must match exactly;
     * - a national number matches an international one only when it is a suffix of it
     *   with at least 7 digits;
     * - two national numbers must be equal (leading zeros ignored).
     */
    fun areSameNumber(a: NormalizedNumber.Valid, b: NormalizedNumber.Valid): Boolean {
        if (a.hasPlus && b.hasPlus) return a.digits == b.digits

        val na = a.digits.trimStart('0')
        val nb = b.digits.trimStart('0')
        if (na.isEmpty() || nb.isEmpty()) return false
        if (na == nb) return true

        val aIsShorter = na.length <= nb.length
        val shorter = if (aIsShorter) na else nb
        val longer = if (aIsShorter) nb else na
        val longerIsInternational = if (aIsShorter) b.hasPlus else a.hasPlus
        return longerIsInternational &&
            shorter.length >= MIN_SUFFIX_MATCH_DIGITS &&
            longer.endsWith(shorter)
    }
}
