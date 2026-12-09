package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallRule
import kotlinx.coroutines.flow.Flow

interface FirewallRuleRepository {
    fun observeAll(): Flow<List<FirewallRule>>

    /** Enabled rules in priority order. Used by the call screening service. */
    suspend fun enabledRules(): List<FirewallRule>

    suspend fun add(draft: FirewallDraft): Long
    suspend fun update(id: Long, draft: FirewallDraft)
    suspend fun setEnabled(id: Long, enabled: Boolean)
    suspend fun delete(id: Long)

    /** Swaps the rule's priority with its neighbour. */
    suspend fun move(id: Long, up: Boolean)
}
