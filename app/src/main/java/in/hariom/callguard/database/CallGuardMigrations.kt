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

    /**
     * v2 -> v3: emergency flag on trusted numbers, rule label on blocked calls and the
     * profiles table. Existing rows are kept; new columns get safe defaults.
     */
    val MIGRATION_2_3: Migration = object : Migration(2, 3) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL(
                "ALTER TABLE `trusted_numbers` ADD COLUMN `is_emergency` INTEGER NOT NULL DEFAULT 0"
            )
            db.execSQL("ALTER TABLE `blocked_calls` ADD COLUMN `rule_label` TEXT")
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `protection_profiles` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`name` TEXT NOT NULL, " +
                    "`mode` TEXT NOT NULL, " +
                    "`blacklist_enabled` INTEGER NOT NULL, " +
                    "`whitelist_enabled` INTEGER NOT NULL, " +
                    "`block_unknown` INTEGER NOT NULL, " +
                    "`list_priority` TEXT NOT NULL, " +
                    "`created_at` INTEGER NOT NULL)"
            )
        }
    }

    /**
     * v4 -> v5: rule id and contact name on blocked calls, plus indexes for the history
     * filters. Existing rows are kept.
     */
    val MIGRATION_4_5: Migration = object : Migration(4, 5) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL("ALTER TABLE `blocked_calls` ADD COLUMN `rule_id` TEXT")
            db.execSQL("ALTER TABLE `blocked_calls` ADD COLUMN `contact_name` TEXT")
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_blocked_calls_reason` " +
                    "ON `blocked_calls` (`reason`)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_blocked_calls_number` " +
                    "ON `blocked_calls` (`number`)"
            )
        }
    }

    /** v5 -> v6: schedules and temporary trusted numbers. Existing data is untouched. */
    val MIGRATION_5_6: Migration = object : Migration(5, 6) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `schedules` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`name` TEXT NOT NULL, " +
                    "`days_mask` INTEGER NOT NULL, " +
                    "`start_minute` INTEGER NOT NULL, " +
                    "`end_minute` INTEGER NOT NULL, " +
                    "`mode` TEXT NOT NULL, " +
                    "`profile_id` INTEGER, " +
                    "`enabled` INTEGER NOT NULL, " +
                    "`created_at` INTEGER NOT NULL)"
            )
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `temporary_exceptions` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`normalized_number` TEXT NOT NULL, " +
                    "`match_key` TEXT NOT NULL, " +
                    "`label` TEXT, " +
                    "`expires_at` INTEGER NOT NULL, " +
                    "`created_at` INTEGER NOT NULL)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_temporary_exceptions_match_key` " +
                    "ON `temporary_exceptions` (`match_key`)"
            )
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS `index_temporary_exceptions_expires_at` " +
                    "ON `temporary_exceptions` (`expires_at`)"
            )
        }
    }

    /** v3 -> v4: adds the firewall rules table. Existing data is untouched. */
    val MIGRATION_3_4: Migration = object : Migration(3, 4) {
        override fun migrate(db: SupportSQLiteDatabase) {
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS `firewall_rules` (" +
                    "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                    "`name` TEXT NOT NULL, " +
                    "`type` TEXT NOT NULL, " +
                    "`rule_value` TEXT NOT NULL, " +
                    "`threshold` INTEGER NOT NULL, " +
                    "`window_minutes` INTEGER NOT NULL, " +
                    "`enabled` INTEGER NOT NULL, " +
                    "`priority` INTEGER NOT NULL, " +
                    "`created_at` INTEGER NOT NULL)"
            )
        }
    }
}
