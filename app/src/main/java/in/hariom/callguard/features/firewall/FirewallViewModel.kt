package `in`.hariom.callguard.features.firewall

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.data.contacts.ContactNumberReader
import `in`.hariom.callguard.data.region.HomeRegionProvider
import `in`.hariom.callguard.domain.firewall.FirewallDraft
import `in`.hariom.callguard.domain.firewall.FirewallInput
import `in`.hariom.callguard.domain.firewall.FirewallMatcher
import `in`.hariom.callguard.domain.firewall.FirewallRule
import `in`.hariom.callguard.domain.firewall.FirewallRuleType
import `in`.hariom.callguard.domain.firewall.FirewallRuleValidator
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.FirewallRuleRepository
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

sealed interface RuleSaveResult {
    data object Saved : RuleSaveResult
    data class Invalid(val message: String) : RuleSaveResult
}

sealed interface ContactImpact {
    data object NeedsPermission : ContactImpact
    data object NotApplicable : ContactImpact
    data class Counts(val matching: Int, val total: Int) : ContactImpact
}

@HiltViewModel
class FirewallViewModel @Inject constructor(
    private val repository: FirewallRuleRepository,
    private val contactNumbers: ContactNumberReader,
    private val homeRegions: HomeRegionProvider
) : ViewModel() {

    val rules: StateFlow<List<FirewallRule>> = repository.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    fun homeRegion(): String? = homeRegions.region()

    suspend fun save(id: Long?, draft: FirewallDraft): RuleSaveResult {
        val problem = FirewallRuleValidator.validate(draft)
        if (problem != null) return RuleSaveResult.Invalid(problem)
        if (id == null) repository.add(draft) else repository.update(id, draft)
        return RuleSaveResult.Saved
    }

    fun setEnabled(id: Long, enabled: Boolean) {
        viewModelScope.launch { repository.setEnabled(id, enabled) }
    }

    fun delete(id: Long) {
        viewModelScope.launch { repository.delete(id) }
    }

    fun move(id: Long, up: Boolean) {
        viewModelScope.launch { repository.move(id, up) }
    }

    /** Counts how many saved contacts a draft rule matches. They would still be allowed. */
    suspend fun previewContacts(draft: FirewallDraft): ContactImpact {
        if (draft.type == FirewallRuleType.REPEATED_CALLER ||
            draft.type == FirewallRuleType.HIDDEN_PRIVATE ||
            draft.type == FirewallRuleType.HIDDEN_UNAVAILABLE
        ) {
            return ContactImpact.NotApplicable
        }
        if (FirewallRuleValidator.validate(draft) != null) return ContactImpact.NotApplicable
        val raw = contactNumbers.readNumbers() ?: return ContactImpact.NeedsPermission

        return withContext(Dispatchers.Default) {
            val rule = FirewallRule(
                id = 0, name = "", type = draft.type, value = draft.value,
                threshold = draft.threshold, windowMinutes = draft.windowMinutes,
                enabled = true, priority = 0, createdAtMillis = 0
            )
            val input = FirewallInput(homeRegion = homeRegion())
            val valid = raw.mapNotNull { PhoneNumberNormalizer.normalize(it) as? NormalizedNumber.Valid }
            ContactImpact.Counts(
                matching = valid.count { FirewallMatcher.matches(rule, it, input) },
                total = valid.size
            )
        }
    }

    /** Which current rule would catch this number. Caller-ID and repeated rules cannot be tested. */
    fun testNumber(raw: String): String {
        val number = PhoneNumberNormalizer.normalize(raw) as? NormalizedNumber.Valid
            ?: return "Enter a valid phone number."
        val input = FirewallInput(rules = rules.value, homeRegion = homeRegion())
        val match = FirewallMatcher.firstMatch(number, input)
            ?: return "No firewall rule matches this number."
        return "The rule \"${match.name}\" would block this number, unless it is saved in " +
            "your contacts, on your whitelist, or an emergency number."
    }
}
