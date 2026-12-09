package `in`.hariom.callguard.data.firewall

import `in`.hariom.callguard.database.dao.FirewallRuleDao
import `in`.hariom.callguard.database.entity.FirewallRuleEntity
import `in`.hariom.callguard.domain.firewall.FirewallDescriber
import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

@Singleton
class FirewallRuleRepositoryImpl @Inject constructor(
    private val dao: FirewallRuleDao
) : FirewallRuleRepository {

    override fun observeAll(): Flow<List<FirewallRule>> =
        dao.observeAll().map { rows -> rows.map { it.toRule() } }

    override suspend fun enabledRules(): List<FirewallRule> =
        dao.enabledRules().map { it.toRule() }

    override suspend fun add(draft: FirewallDraft): Long = dao.insert(
        FirewallRuleEntity(
            name = draft.name.trim().ifBlank { FirewallDescriber.defaultName(draft) },
            type = draft.type.name,
            ruleValue = draft.value.trim(),
            threshold = draft.threshold,
            windowMinutes = draft.windowMinutes,
            enabled = true,
            priority = dao.maxPriority() + 1,
            createdAtMillis = System.currentTimeMillis()
        )
    )

    override suspend fun update(id: Long, draft: FirewallDraft) {
        val current = dao.findById(id) ?: return
        dao.update(
            current.copy(
                name = draft.name.trim().ifBlank { FirewallDescriber.defaultName(draft) },
                type = draft.type.name,
                ruleValue = draft.value.trim(),
                threshold = draft.threshold,
                windowMinutes = draft.windowMinutes
            )
        )
    }

    override suspend fun setEnabled(id: Long, enabled: Boolean) = dao.setEnabled(id, enabled)

    override suspend fun delete(id: Long) = dao.deleteById(id)

    override suspend fun move(id: Long, up: Boolean) {
        val ordered = dao.observeAll().first()
        val index = ordered.indexOfFirst { it.id == id }
        val neighbourIndex = if (up) index - 1 else index + 1
        if (index < 0 || neighbourIndex !in ordered.indices) return
        dao.swapPriorities(ordered[index], ordered[neighbourIndex])
    }

    private fun FirewallRuleEntity.toRule() = FirewallRule(
        id = id,
        name = name,
        type = FirewallRuleType.fromName(type),
        value = ruleValue,
        threshold = threshold,
        windowMinutes = windowMinutes,
        enabled = enabled,
        priority = priority,
        createdAtMillis = createdAtMillis
    )
}
