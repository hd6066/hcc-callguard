package `in`.hariom.callguard.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.domain.analytics.ChartBucket

/**
 * A simple bar chart built from ordinary composables, so it scales with large text and is read
 * aloud as one summary ([description]) instead of bar by bar. Heights are relative to the
 * largest bar; an empty bar is a real zero.
 */
@Composable
fun BarChart(
    buckets: List<ChartBucket>,
    description: String,
    modifier: Modifier = Modifier,
    barAreaHeight: Dp = 100.dp
) {
    val largest = buckets.maxOfOrNull { it.count } ?: 0
    val barColor = MaterialTheme.colorScheme.primary
    val emptyColor = MaterialTheme.colorScheme.outline.copy(alpha = 0.3f)

    Row(
        modifier = modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { contentDescription = description },
        horizontalArrangement = Arrangement.spacedBy(2.dp),
        verticalAlignment = Alignment.Bottom
    ) {
        buckets.forEach { bucket ->
            val fraction = if (largest == 0) 0f else bucket.count / largest.toFloat()
            Column(
                modifier = Modifier.weight(1f),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Text(
                    text = if (bucket.count > 0) bucket.count.toString() else "",
                    style = MaterialTheme.typography.labelSmall,
                    maxLines = 1
                )
                Box(
                    modifier = Modifier
                        .fillMaxWidth(0.7f)
                        .height(maxOf(barAreaHeight * fraction, 2.dp))
                        .background(
                            color = if (bucket.count > 0) barColor else emptyColor,
                            shape = RoundedCornerShape(topStart = 4.dp, topEnd = 4.dp)
                        )
                )
                Text(
                    text = bucket.label,
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Clip
                )
            }
        }
    }
}
