package `in`.hariom.callguard.domain.whatsapp

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class WhatsAppNotificationClassifierTest {

    private fun info(
        category: String? = null,
        summary: Boolean = false,
        group: Boolean = false,
        chronometer: Boolean = false,
        fullScreen: Boolean = false,
        actions: List<String> = emptyList()
    ) = WhatsAppNotificationInfo(category, summary, group, chronometer, fullScreen, actions)

    private fun classify(info: WhatsAppNotificationInfo) = WhatsAppNotificationClassifier.classify(info)

    // ---- classification

    @Test
    fun singleChatMessage_isAMessage() {
        assertEquals(WhatsAppEvent.MESSAGE, classify(info(category = "msg", actions = listOf("Reply", "Mark as read"))))
    }

    @Test
    fun groupChatsAndSummaries_areIgnored() {
        assertEquals(WhatsAppEvent.IGNORED, classify(info(category = "msg", group = true)))
        assertEquals(WhatsAppEvent.IGNORED, classify(info(category = "msg", summary = true)))
    }

    @Test
    fun ringingCall_hasTwoButtonsAndNoTimer() {
        assertEquals(WhatsAppEvent.INCOMING_CALL, classify(info(category = "call", actions = listOf("Decline", "Answer"))))
    }

    @Test
    fun ongoingCall_isNeverTreatedAsRinging() {
        assertEquals(WhatsAppEvent.OTHER_CALL, classify(info(category = "call", actions = listOf("Hang up"))))
        assertEquals(
            WhatsAppEvent.OTHER_CALL,
            classify(info(category = "call", chronometer = true, actions = listOf("Mute", "Hang up")))
        )
    }

    @Test
    fun callWithoutCategory_needsAFullScreenIntentAndTwoButtons() {
        assertEquals(
            WhatsAppEvent.INCOMING_CALL,
            classify(info(fullScreen = true, actions = listOf("Decline", "Answer")))
        )
        assertEquals(WhatsAppEvent.IGNORED, classify(info(actions = listOf("Decline", "Answer"))))
    }

    @Test
    fun unrelatedNotifications_areIgnored() {
        assertEquals(WhatsAppEvent.IGNORED, classify(info(category = "status")))
        assertEquals(WhatsAppEvent.IGNORED, classify(info()))
    }

    // ---- sender detection

    @Test
    fun phoneNumberTitles_areUnknownSenders() {
        assertEquals("+919876543210", WhatsAppNotificationClassifier.senderNumber("+91 98765 43210")?.canonical)
        assertEquals("9876543210", WhatsAppNotificationClassifier.senderNumber("98765 43210")?.canonical)
        assertNotNull(WhatsAppNotificationClassifier.senderNumber("\u202A+91 98765 43210\u202C"))
    }

    @Test
    fun namesAndOtherTitles_areLeftAlone() {
        assertNull(WhatsAppNotificationClassifier.senderNumber("Asha"))
        assertNull(WhatsAppNotificationClassifier.senderNumber("Family group"))
        assertNull(WhatsAppNotificationClassifier.senderNumber("Asha 98765 43210"))
        assertNull(WhatsAppNotificationClassifier.senderNumber("+91 98765 43210 ~Rahul"))
        assertNull(WhatsAppNotificationClassifier.senderNumber("123456"))
        assertNull(WhatsAppNotificationClassifier.senderNumber(""))
        assertNull(WhatsAppNotificationClassifier.senderNumber(null))
    }

    // ---- decline button lookup

    @Test
    fun keywords_areTrimmedLowerCasedAndNonEmpty() {
        assertEquals(listOf("decline", "reject"), WhatsAppNotificationClassifier.parseKeywords(" Decline, REJECT ,, "))
        assertEquals(emptyList<String>(), WhatsAppNotificationClassifier.parseKeywords(" , ,"))
    }

    @Test
    fun declineButton_isFoundByItsLabel_inAnyPosition() {
        val keywords = listOf("decline", "reject")
        assertEquals(0, WhatsAppNotificationClassifier.findDeclineAction(listOf("Decline", "Answer"), keywords))
        assertEquals(1, WhatsAppNotificationClassifier.findDeclineAction(listOf("Answer", "DECLINE call"), keywords))
    }

    @Test
    fun declineButton_workForOtherLanguagesWhenTheWordIsAdded() {
        val keywords = WhatsAppNotificationClassifier.parseKeywords("decline, अस्वीकार")
        assertEquals(1, WhatsAppNotificationClassifier.findDeclineAction(listOf("जवाब दें", "अस्वीकार करें"), keywords))
    }

    @Test
    fun noMatchingButton_meansNothingIsPressed() {
        val keywords = listOf("decline", "reject")
        assertNull(WhatsAppNotificationClassifier.findDeclineAction(listOf("Answer", "Hang up"), keywords))
        assertNull(WhatsAppNotificationClassifier.findDeclineAction(listOf("Decline"), emptyList()))
        assertNull(WhatsAppNotificationClassifier.findDeclineAction(emptyList(), keywords))
    }
}
