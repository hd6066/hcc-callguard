package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.PrimaryKey

/**
 * Minimal key/value table that gives Room a valid schema (version 1).
 * Feature tables (rules, history, schedules) arrive in later phases
 * through explicit, backward-compatible migrations.
 */
@Entity(tableName = "app_meta")
data class AppMetaEntity(
    @PrimaryKey
    @ColumnInfo(name = "meta_key")
    val metaKey: String,
    @ColumnInfo(name = "meta_value")
    val metaValue: String
)
