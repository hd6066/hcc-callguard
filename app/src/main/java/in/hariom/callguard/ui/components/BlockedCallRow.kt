package `in`.hariom.callguard.ui.components

import android.text.format.DateUtils
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Block
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.ui.theme.StatusRed

val DecisionReason.displayText: String
    get() = when (this) {
        DecisionReason.BLACKLISTED -> "On your blacklist"
        DecisionReason.UNSAVED_STRICT -> "Not in your contacts (Strict mode)"
        DecisionReason.EMERGENCY_NUMBER -> "Emergency number"
        DecisionReason.UNKNOWN_CALLER_SMART -> "Not in your contacts (Smart rule)"
        DecisionReason.FIREWALL_RULE -> "Firewall rule"
        DecisionReason.FIREWALL_HIDDEN -> "Firewall rule for hidden caller ID"
        DecisionReason.PROTECTION_OFF -> "Protection was off"
        DecisionReason.NOT_INCOMING_CALL -> "Not an incoming call"
        DecisionReason.HIDDEN_NUMBER -> "Hidden number"
        DecisionReason.INVALID_NUMBER -> "Invalid number"
        DecisionReason.TRUSTED_NUMBER -> "Trusted number"
        DecisionReason.SAVED_CONTACT -> "Saved contact"
        DecisionReason.SMART_NO_RULE_MATCHED -> "No rule matched (Smart mode)"
        DecisionReason.CONTACTS_PERMISSION_MISSING -> "Contacts access missing"
        DecisionReason.LOOKUP_ERROR -> "Contact lookup failed"
        DecisionReason.SCREENING_TIMEOUT -> "Screening took too long"
        DecisionReason.INTERNAL_ERROR -> "Unknown reason"
    }

@Composable
fun BlockedCallRow(call: BlockedCall, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val time = remember(call.timestampMillis) {
        DateUtils.formatDateTime(
            context,
            call.timestampMillis,
            DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_ABBREV_MONTH
        )
    }
    Row(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Icon(imageVector = Icons.Filled.Block, contentDescription = null, tint = StatusRed)
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = call.number ?: "Hidden number",
                style = MaterialTheme.typography.titleMedium
            )
            Text(
                text = call.ruleLabel?.let { "${call.reason.displayText} ($it)" } ?: call.reason.displayText,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        Text(
            text = time,
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}
