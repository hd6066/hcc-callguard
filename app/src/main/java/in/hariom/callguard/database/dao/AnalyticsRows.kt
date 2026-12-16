package `in`.hariom.callguard.database.dao

/** Result rows of the aggregate queries. Column aliases in the SQL match these names. */
data class ReasonCountRow(val reason: String, val total: Int)

data class ModeCountRow(val mode: String, val total: Int)

data class TopNumberRow(
    val number: String,
    val contactName: String?,
    val total: Int,
    val lastTimestamp: Long
)
