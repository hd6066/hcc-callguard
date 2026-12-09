package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "protection_profiles")
data class ProtectionProfileEntity(
    @PrimaryKey(autoGenerate = true)
    @ColumnInfo(name = "id")
    val id: Long = 0,
    @ColumnInfo(name = "name")
    val name: String,
    @ColumnInfo(name = "mode")
    val mode: String,
    @ColumnInfo(name = "blacklist_enabled")
    val blacklistEnabled: Boolean,
    @ColumnInfo(name = "whitelist_enabled")
    val whitelistEnabled: Boolean,
    @ColumnInfo(name = "block_unknown")
    val blockUnknown: Boolean,
    @ColumnInfo(name = "list_priority")
    val listPriority: String,
    @ColumnInfo(name = "created_at")
    val createdAtMillis: Long
)
