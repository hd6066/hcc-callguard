package `in`.hariom.callguard.domain.model

data class WhatsAppSettings(
    val enabled: Boolean = false,
    val hideMessages: Boolean = true,
    val declineCalls: Boolean = true,
    val declineKeywords: String = DEFAULT_DECLINE_KEYWORDS,
    val hiddenCount: Int = 0,
    val declinedCount: Int = 0,
    val declineMissingCount: Int = 0,
    val lastEvent: String = "",
    val lastEventMillis: Long = 0L
) {
    companion object {
        const val DEFAULT_DECLINE_KEYWORDS = "decline, reject, अस्वीकार"
    }
}
