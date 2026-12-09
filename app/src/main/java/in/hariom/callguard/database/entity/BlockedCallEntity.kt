package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "blocked_calls",
    indices = [
        Index(value = ["timestamp"]),
        Index(value = ["reason"]),
        Index(value = ["number"])
    ]
)
data class BlockedCallEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "timestamp")
    val timestampMillis: Long,
    @ColumnInfo(name = "number")
    val number: String?,
    @ColumnInfo(name = "reason")
    val reason: String,
    @ColumnInfo(name = "mode")
    val mode: String,
    @ColumnInfo(name = "rule_label")
    val ruleLabel: String? = null,
    @ColumnInfo(name = "rule_id")
    val ruleId: String? = null,
    @ColumnInfo(name = "contact_name")
    val contactName: String? = null
)
