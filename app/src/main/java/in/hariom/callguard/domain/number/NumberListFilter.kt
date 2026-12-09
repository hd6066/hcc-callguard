package `in`.hariom.callguard.domain.number

import `in`.hariom.callguard.domain.model.ListSort
import `in`.hariom.callguard.domain.model.NumberEntry

object NumberListFilter {

    /** Searches names and numbers (digits only, so "98765 43" finds "+919876543210"). */
    fun apply(entries: List<NumberEntry>, query: String, sort: ListSort): List<NumberEntry> {
        val text = query.trim()
        val digits = text.filter { it in '0'..'9' }
        val filtered = if (text.isEmpty()) {
            entries
        } else {
            entries.filter { entry ->
                entry.label.contains(text, ignoreCase = true) ||
                    entry.number.contains(text) ||
                    (digits.isNotEmpty() && entry.number.filter { it in '0'..'9' }.contains(digits))
            }
        }
        return when (sort) {
            ListSort.NEWEST -> filtered.sortedByDescending { it.createdAtMillis }
            ListSort.OLDEST -> filtered.sortedBy { it.createdAtMillis }
            ListSort.NAME -> filtered.sortedWith(
                compareBy<NumberEntry> { it.label.isBlank() }.thenBy { it.label.lowercase() }
            )
            ListSort.NUMBER -> filtered.sortedBy { it.number }
        }
    }
}
