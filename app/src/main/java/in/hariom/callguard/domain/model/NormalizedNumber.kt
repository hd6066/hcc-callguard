package `in`.hariom.callguard.domain.model

sealed interface NormalizedNumber {

    /** A usable number. [digits] holds digits only; [hasPlus] marks international format. */
    data class Valid(val digits: String, val hasPlus: Boolean) : NormalizedNumber {
        val canonical: String
            get() = if (hasPlus) "+$digits" else digits

        /** Short key used only to find candidates in the database. */
        val matchKey: String
            get() = digits.trimStart('0').takeLast(NormalizedNumber.MATCH_KEY_LENGTH)
    }

    /** No number was provided: private, restricted or unavailable caller ID. */
    data object Hidden : NormalizedNumber

    /** A value was provided but it is not a phone number. */
    data object Invalid : NormalizedNumber

    companion object {
        const val MATCH_KEY_LENGTH = 7
    }
}
