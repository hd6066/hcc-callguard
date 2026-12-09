package `in`.hariom.callguard.domain.model

enum class ListPriority {
    /** A number on both lists is blocked. */
    BLACKLIST_FIRST,

    /** A number on both lists is allowed. */
    WHITELIST_FIRST;

    companion object {
        fun fromName(name: String?): ListPriority =
            entries.firstOrNull { it.name == name } ?: BLACKLIST_FIRST
    }
}

/** Settings for Smart mode. Strict mode ignores these. */
data class SmartRules(
    val blacklistEnabled: Boolean = true,
    val whitelistEnabled: Boolean = true,
    val blockUnknownCallers: Boolean = false,
    val listPriority: ListPriority = ListPriority.BLACKLIST_FIRST
)
