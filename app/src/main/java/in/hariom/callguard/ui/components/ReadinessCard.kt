package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Error
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.domain.model.ProtectionReadiness
import `in`.hariom.callguard.domain.model.ReadinessLevel
import `in`.hariom.callguard.domain.model.ScreeningRoleStatus
import `in`.hariom.callguard.ui.theme.StatusAmber
import `in`.hariom.callguard.ui.theme.StatusGreen
import `in`.hariom.callguard.ui.theme.StatusRed

/** Protection readiness indicator. Tapping opens the setup wizard. */
@Composable
fun ReadinessCard(
    readiness: ProtectionReadiness,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val level = readiness.level
    val icon = when (level) {
        ReadinessLevel.READY -> Icons.Filled.CheckCircle
        ReadinessLevel.ATTENTION -> Icons.Filled.Warning
        ReadinessLevel.NOT_READY -> Icons.Filled.Error
    }
    val tint = when (level) {
        ReadinessLevel.READY -> StatusGreen
        ReadinessLevel.ATTENTION -> StatusAmber
        ReadinessLevel.NOT_READY -> StatusRed
    }
    val title = when (level) {
        ReadinessLevel.READY -> "Ready for protection"
        ReadinessLevel.ATTENTION -> "Setup needs attention"
        ReadinessLevel.NOT_READY ->
            if (readiness.role == ScreeningRoleStatus.UNAVAILABLE) {
                "Call screening unavailable"
            } else {
                "Setup required"
            }
    }
    val body = when (level) {
        ReadinessLevel.READY ->
            "Contacts access and the call screening role are both set."
        ReadinessLevel.ATTENTION ->
            "HCC CALLGUARD is your call screening app, but Contacts access is missing. " +
                "Strict mode and the unknown-caller rule need it."
        ReadinessLevel.NOT_READY ->
            if (readiness.role == ScreeningRoleStatus.UNAVAILABLE) {
                "This device does not offer the call screening role, so calls cannot be screened here."
            } else {
                "Choose HCC CALLGUARD as your call screening app to get started."
            }
    }

    PremiumCard(modifier = modifier, onClick = onClick) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Icon(imageVector = icon, contentDescription = null, tint = tint)
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Text(text = title, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = body,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            Icon(
                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}
