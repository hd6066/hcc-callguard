package `in`.hariom.callguard.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp

/** Large animated protection switch. It reports the requested state; the caller persists it. */
@Composable
fun ProtectionToggle(
    enabled: Boolean,
    onToggle: (Boolean) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = MaterialTheme.colorScheme
    val coreColor by animateColorAsState(
        targetValue = if (enabled) colors.primary else colors.surfaceVariant,
        animationSpec = tween(350),
        label = "protectionCore"
    )
    val iconColor by animateColorAsState(
        targetValue = if (enabled) colors.onPrimary else colors.onSurfaceVariant,
        animationSpec = tween(350),
        label = "protectionIcon"
    )
    val ringAlpha by animateFloatAsState(
        targetValue = if (enabled) 0.22f else 0f,
        animationSpec = tween(450),
        label = "protectionRing"
    )
    val pulseTransition = rememberInfiniteTransition(label = "protectionPulse")
    val pulse by pulseTransition.animateFloat(
        initialValue = 1f,
        targetValue = 1.07f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1600, easing = FastOutSlowInEasing),
            repeatMode = RepeatMode.Reverse
        ),
        label = "pulse"
    )

    Box(modifier = modifier.size(220.dp), contentAlignment = Alignment.Center) {
        Box(
            modifier = Modifier
                .size(220.dp)
                .scale(if (enabled) pulse else 1f)
                .background(colors.primary.copy(alpha = ringAlpha), CircleShape)
        )
        Box(
            modifier = Modifier
                .size(170.dp)
                .clip(CircleShape)
                .background(coreColor)
                .semantics { contentDescription = "Protection" }
                .toggleable(
                    value = enabled,
                    role = Role.Switch,
                    onValueChange = onToggle
                ),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = Icons.Filled.Shield,
                contentDescription = null,
                tint = iconColor,
                modifier = Modifier.size(72.dp)
            )
        }
    }
}
