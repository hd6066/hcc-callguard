package `in`.hariom.callguard.database

import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase

object CallGuardMigrations {

    /** v1 -> v2: adds trusted/blocked number tables and the blocked call log. Existing data is kept. */
    val MIGRATION_1_2: Migration = object : Migration(1, 2) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `trusted_numbers` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`normalized_number` TEXT NOT NULL, " +
                    "`match_key` TEXT NOT NULL, " +
                    "`label` TEXT, " +
                    "`created_at` INTEGER NOT NULL)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_trusted_numbers_match_key` " +
                    "ON `trusted_numbers` (`match_key`)"
            )
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `blocked_numbers` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`normalized_number` TEXT NOT NULL, " +
                    "`match_key` TEXT NOT NULL, " +
                    "`label` TEXT, " +
                    "`created_at` INTEGER NOT NULL)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_blocked_numbers_match_key` " +
                    "ON `blocked_numbers` (`match_key`)"
            )
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `blocked_calls` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`timestamp` INTEGER NOT NULL, " +
                    "`number` TEXT, " +
                    "`reason` TEXT NOT NULL, " +
                    "`mode` TEXT NOT NULL)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_blocked_calls_timestamp` " +
                    "ON `blocked_calls` (`timestamp`)"
            )
        }
    }
}
