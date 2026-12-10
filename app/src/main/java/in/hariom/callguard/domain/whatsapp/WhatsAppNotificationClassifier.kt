package `in`.hariom.callguard.domain.whatsapp

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import java.util.Locale

enum class WhatsAppEvent {
    /** A ringing call, not yet answered. */
    INCOMING_CALL,

    /** A call that is ongoing or otherwise not ringing. Never touched. */
    OTHER_CALL,

    /** A message from a single chat. */
    MESSAGE,

    /** Group chats, summaries and anything else. Never touched. */
    IGNORED
}

/** The only parts of a notification this feature looks at. The message text is not one of them. */
data class WhatsAppNotificationInfo(
    val category: String?,
    val isGroupSummary: Boolean,
    val isGroupConversation: Boolean,
    val showsChronometer: Boolean,
    val hasFullScreenIntent: Boolean,
    val actionTitles: List<String>
)

object WhatsAppNotificationClassifier {

    const val CATEGORY_CALL = "call"
    const val CATEGORY_MESSAGE = "msg"

    private val NUMBER_SEPARATORS: Set<Char> = setOf(
        '+', ' ', '-', '(', ')', '.',
        '\u00A0', '\u202F', '\u200E', '\u200F',
        '\u202A', '\u202B', '\u202C', '\u202D', '\u202E'
    )

    private const val MIN_NUMBER_DIGITS = 7

    fun classify(info: WhatsAppNotificationInfo): WhatsAppEvent {
        if (info.isGroupSummary || info.isGroupConversation) return WhatsAppEvent.IGNORED
        val looksRinging = info.actionTitles.size >= 2 && !info.showsChronometer
        return when {
            info.category == CATEGORY_CALL ->
                if (looksRinging) WhatsAppEvent.INCOMING_CALL else WhatsAppEvent.OTHER_CALL
            info.category == CATEGORY_MESSAGE -> WhatsAppEvent.MESSAGE
            info.category == null && info.hasFullScreenIntent && looksRinging ->
                WhatsAppEvent.INCOMING_CALL
            else -> WhatsAppEvent.IGNORED
        }
    }

    /**
     * WhatsApp shows a sender's phone number as the title when the sender is not in the phone's
     * contacts, and a name otherwise. Only a title that is purely a phone number is treated as
     * an unknown sender; a name is left alone.
     */
    fun senderNumber(title: String?): NormalizedNumber.Valid? {
        val text = title?.trim().orEmpty()
        if (text.isEmpty()) return null
        if (text.any { it !in '0'..'9' && it !in NUMBER_SEPARATORS }) return null
        if (text.count { it in '0'..'9' } < MIN_NUMBER_DIGITS) return null
        return PhoneNumberNormalizer.normalize(text) as? NormalizedNumber.Valid
    }

    /** Words are comma separated, compared in lower case. */
    fun parseKeywords(text: String): List<String> =
        text.split(',')
            .map { it.trim().lowercase(Locale.ROOT) }
            .filter { it.isNotEmpty() }

    /** Index of the first button whose label contains one of the words, or null. */
    fun findDeclineAction(actionTitles: List<String>, keywords: List<String>): Int? {
        if (keywords.isEmpty()) return null
        val index = actionTitles.indexOfFirst { title ->
            val label = title.lowercase(Locale.ROOT)
            keywords.any { label.contains(it) }
        }
        return index.takeIf { it >= 0 }
    }
}
