package `in`.hariom.callguard.domain.automation

/** A number that is trusted until [expiresAtMillis], then forgotten. */
data class TemporaryException(
    val id: Long,
    val number: String,
    val label: String,
    val expiresAtMillis: Long
) {
    val title: String
        get() = label.ifBlank { number }
}
