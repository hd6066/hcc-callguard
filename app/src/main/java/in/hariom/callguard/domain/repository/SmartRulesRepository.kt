package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.SmartRules
import kotlinx.coroutines.flow.Flow

interface SmartRulesRepository {
    val rules: Flow<SmartRules>
    suspend fun get(): SmartRules
    suspend fun set(rules: SmartRules)
}
