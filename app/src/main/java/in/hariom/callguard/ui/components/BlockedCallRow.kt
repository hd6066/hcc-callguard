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
import `in`.hariom.callguard.domain.model.ProtectionMode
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

private val ProtectionMode.shortLabel: String
    get() = when (this) {
        ProtectionMode.STRICT -> "Strict"
        ProtectionMode.SMART -> "Smart"
    }

@Composable
fun BlockedCallRow(
    call: BlockedCall,
    modifier: Modifier = Modifier,
    trailing: (@Composable () -> Unit)? = null
) {
    val context = LocalContext.current
    val time = remember(call.timestampMillis) {
        DateUtils.formatDateTime(
            context,
            call.timestampMillis,
            DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_ABBREV_MONTH
        )
    }
    val title = call.contactName ?: call.number ?: "Hidden number"
    val reason = call.ruleLabel?.let { "${call.reason.displayText} ($it)" } ?: call.reason.displayText
    val details = buildString {
        if (call.contactName != null && call.number != null) append("${call.number} · ")
        append(call.mode.shortLabel)
        call.ruleId?.let { append(" · $it") }
    }

    Row(
        modifier = modifier
            .fillMaxWidth()
            .padding(start = 16.dp, top = 12.dp, bottom = 12.dp, end = if (trailing == null) 16.dp else 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Icon(imageVector = Icons.Filled.Block, contentDescription = null, tint = StatusRed)
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, style = MaterialTheme.typography.titleMedium)
            Text(
                text = reason,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            Text(
                text = "$time · $details",
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        trailing?.invoke()
    }
}
