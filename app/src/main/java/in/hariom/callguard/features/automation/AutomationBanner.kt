package `in`.hariom.callguard.features.automation

import android.text.format.DateUtils
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.ViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.automation.AutomationState
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.repository.AutomationStateRepository
import `in`.hariom.callguard.ui.components.PremiumCard
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn

@HiltViewModel
class AutomationBannerViewModel @Inject constructor(
    repository: AutomationStateRepository
) : ViewModel() {
    val state: StateFlow<AutomationState> = repository.state
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), AutomationState())
}

/** Shown on the Dashboard only while a schedule or temporary protection is running. */
@Composable
fun AutomationBanner(
    onOpen: () -> Unit,
    viewModel: AutomationBannerViewModel = hiltViewModel()
) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    if (state.activeKey == null) return

    val context = LocalContext.current
    val until = DateUtils.formatDateTime(
        context,
        state.activeUntilMillis,
        DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_WEEKDAY or DateUtils.FORMAT_ABBREV_WEEKDAY
    )
    val mode = if (state.activeMode == ProtectionMode.STRICT) "Strict" else "Smart"

    PremiumCard(onClick = onOpen) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text("Automation: ${state.activeName}", style = MaterialTheme.typography.titleMedium)
            Text(
                text = if (state.manualOverride) {
                    "You changed protection yourself, so automation will not change it again " +
                        "until this ends ($until)."
                } else {
                    "Protection is ON in $mode mode until $until."
                },
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}
