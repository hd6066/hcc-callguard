package `in`.hariom.callguard.domain.firewall

/**
 * Simple number patterns, deliberately not regular expressions:
 * digits match themselves, X matches any one digit, and a trailing * matches any digits.
 */
object PatternMatcher {

    private val VALID = Regex("^\\+?[0-9Xx]{1,15}\\*?$")
    private const val MIN_FIXED_DIGITS = 3

    fun validate(pattern: String): String? {
        val text = pattern.trim()
        if (!VALID.matches(text)) {
            return "Use digits, X for any digit, and * only at the end. Example: +1900* or 98XXXXX210."
        }
        val fixedDigits = text.count { it in '0'..'9' }
        if (fixedDigits < MIN_FIXED_DIGITS) {
            return "A pattern needs at least $MIN_FIXED_DIGITS fixed digits so it cannot match everything."
        }
        return null
    }

    /** [pattern] has no leading plus. [target] is digits only. */
    fun matches(pattern: String, target: String): Boolean {
        val text = pattern.uppercase()
        val open = text.endsWith("*")
        val stem = if (open) text.dropLast(1) else text
        if (open) {
            if (target.length < stem.length) return false
        } else if (target.length != stem.length) {
            return false
        }
        return stem.indices.all { index -> stem[index] == 'X' || stem[index] == target[index] }
    }
}
