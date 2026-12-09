package `in`.hariom.callguard.domain.model

/** One row of the whitelist or blacklist. [number] is the canonical form. */
data class NumberEntry(
    val id: Long,
    val number: String,
    val label: String,
    val isEmergency: Boolean,
    val createdAtMillis: Long
) {
    val title: String
        get() = label.ifBlank { number }
}

/** What the engine needs to know about a matching list entry. */
data class NumberMatch(
    val id: Long,
    val label: String,
    val isEmergency: Boolean
)

enum class ListSort {
    NEWEST,
    OLDEST,
    NAME,
    NUMBER
}

sealed interface SaveResult {
    data class Saved(val id: Long) : SaveResult
    data class Duplicate(val existing: NumberEntry) : SaveResult
    data object InvalidNumber : SaveResult
    data object NotFound : SaveResult
}
