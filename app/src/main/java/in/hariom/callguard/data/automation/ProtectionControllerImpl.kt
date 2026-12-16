package `in`.hariom.callguard.data.automation

import `in`.hariom.callguard.domain.automation.ProtectionController
import `in`.hariom.callguard.domain.automation.ProtectionSnapshot
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.SmartRulesRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.first

@Singleton
class ProtectionControllerImpl @Inject constructor(
    private val settings: SettingsRepository,
    private val smartRules: SmartRulesRepository
) : ProtectionController {

    override suspend fun current(): ProtectionSnapshot = ProtectionSnapshot(
        enabled = settings.protectionEnabled.first(),
        mode = settings.protectionMode.first(),
        rules = smartRules.get()
    )

    override suspend fun apply(snapshot: ProtectionSnapshot) {
        settings.setProtectionMode(snapshot.mode)
        smartRules.set(snapshot.rules)
        settings.setProtectionEnabled(snapshot.enabled)
    }
}
