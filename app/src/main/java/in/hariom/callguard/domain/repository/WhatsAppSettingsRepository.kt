package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.WhatsAppSettings
import kotlinx.coroutines.flow.Flow

interface WhatsAppSettingsRepository {
    val settings: Flow<WhatsAppSettings>
    suspend fun get(): WhatsAppSettings

    suspend fun setEnabled(enabled: Boolean)
    suspend fun setHideMessages(enabled: Boolean)
    suspend fun setDeclineCalls(enabled: Boolean)
    suspend fun setDeclineKeywords(keywords: String)

    /** A short, anonymous description such as "Message hidden". Never a name or number. */
    suspend fun recordEvent(text: String, nowMillis: Long)

    suspend fun countHidden()
    suspend fun countDeclined()
    suspend fun countDeclineMissing()
}
