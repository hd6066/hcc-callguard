package `in`.hariom.callguard.domain.analytics

import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ProtectionMode

data class ReasonCount(val reason: DecisionReason, val count: Int)

data class ModeCount(val mode: ProtectionMode, val count: Int)

data class TopNumber(
    val number: String,
    val contactName: String?,
    val count: Int,
    val lastMillis: Long
)

enum class ChartGranularity {
    DAILY,
    WEEKLY,
    MONTHLY
}

/** One bar of a chart. [startMillis] is the start of the day, week or month it stands for. */
data class ChartBucket(
    val label: String,
    val startMillis: Long,
    val count: Int
)
