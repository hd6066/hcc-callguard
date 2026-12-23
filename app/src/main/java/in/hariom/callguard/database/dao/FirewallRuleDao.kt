package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Transaction
import androidx.room.Update
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
import kotlinx.coroutines.flow.Flow

@Dao
abstract class FirewallRuleDao {
    @Insert
    abstract suspend fun insert(entity: FirewallRuleEntity): Long

    @Update
    abstract suspend fun update(entity: FirewallRuleEntity)

    @Query("DELETE FROM firewall_rules")
    abstract suspend fun deleteAll()

    @Query("DELETE FROM firewall_rules WHERE id = :id")
    abstract suspend fun deleteById(id: Long)

    @Query("SELECT * FROM firewall_rules WHERE id = :id")
    abstract suspend fun findById(id: Long): FirewallRuleEntity?

    @Query("SELECT * FROM firewall_rules ORDER BY priority ASC, id ASC")
    abstract fun observeAll(): Flow<List<FirewallRuleEntity>>

    @Query("SELECT * FROM firewall_rules WHERE enabled = 1 ORDER BY priority ASC, id ASC")
    abstract suspend fun enabledRules(): List<FirewallRuleEntity>

    @Query("SELECT COALESCE(MAX(priority), 0) FROM firewall_rules")
    abstract suspend fun maxPriority(): Int

    @Query("UPDATE firewall_rules SET enabled = :enabled WHERE id = :id")
    abstract suspend fun setEnabled(id: Long, enabled: Boolean)

    @Query("UPDATE firewall_rules SET priority = :priority WHERE id = :id")
    abstract suspend fun setPriority(id: Long, priority: Int)

    @Transaction
    open suspend fun swapPriorities(first: FirewallRuleEntity, second: FirewallRuleEntity) {
        setPriority(first.id, second.priority)
        setPriority(second.id, first.priority)
    }
}
