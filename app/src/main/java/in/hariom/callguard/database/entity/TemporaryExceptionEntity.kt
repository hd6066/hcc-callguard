package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "temporary_exceptions",
    indices = [Index(value = ["match_key"]), Index(value = ["expires_at"])]
)
data class TemporaryExceptionEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "normalized_number")
    val normalizedNumber: String,
    @ColumnInfo(name = "match_key")
    val matchKey: String,
    @ColumnInfo(name = "label")
    val label: String?,
    @ColumnInfo(name = "expires_at")
    val expiresAtMillis: Long,
    @ColumnInfo(name = "created_at")
    val createdAtMillis: Long
)
