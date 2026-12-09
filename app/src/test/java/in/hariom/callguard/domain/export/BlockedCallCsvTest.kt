package `in`.hariom.callguard.domain.export

import `in`.hariom.callguard.domain.model.BlockedCall
import `in`.hariom.callguard.domain.model.DecisionReason
import `in`.hariom.callguard.domain.model.ProtectionMode
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BlockedCallCsvTest {

    private val utc = ZoneId.of("UTC")

    private fun call(
        number: String? = "+919876543210",
        contact: String? = null,
        label: String? = null,
        ruleId: String? = "blacklist:5"
    ) = BlockedCall(
        id = 1, timestampMillis = 0L, number = number,
        reason = DecisionReason.BLACKLISTED, mode = ProtectionMode.STRICT,
        ruleLabel = label, ruleId = ruleId, contactName = contact
    )

    @Test
    fun emptyHistory_isJustTheHeader() {
        assertEquals(BlockedCallCsv.HEADER + "\r\n", BlockedCallCsv.build(emptyList(), utc))
    }

    @Test
    fun oneRow_hasAllColumnsInOrder() {
        val csv = BlockedCallCsv.build(listOf(call(contact = "Asha", label = "Spam")), utc)
        val row = csv.lines()[1]
        assertEquals(
            "1970-01-01 00:00:00,0,+919876543210,Asha,BLACKLISTED,STRICT,blacklist:5,Spam",
            row
        )
    }

    @Test
    fun hiddenNumber_leavesTheNumberEmpty() {
        val row = BlockedCallCsv.build(listOf(call(number = null)), utc).lines()[1]
        assertTrue(row.startsWith("1970-01-01 00:00:00,0,,"))
    }

    @Test
    fun commasAndQuotes_areQuoted() {
        assertEquals("\"Smith, John\"", BlockedCallCsv.escape("Smith, John"))
        assertEquals("\"He said \"\"hi\"\"\"", BlockedCallCsv.escape("He said \"hi\""))
    }

    @Test
    fun userText_isProtectedAgainstSpreadsheetFormulas() {
        assertEquals("'=SUM(A1)", BlockedCallCsv.escape("=SUM(A1)"))
        assertEquals("'+1+1", BlockedCallCsv.escape("+1+1"))
        assertEquals("'-2", BlockedCallCsv.escape("-2"))
        assertEquals("'@cmd", BlockedCallCsv.escape("@cmd"))
    }

    @Test
    fun generatedValues_areLeftAlone() {
        assertEquals("+919876543210", BlockedCallCsv.escape("+919876543210", generated = true))
    }

    @Test
    fun nullAndEmpty_becomeEmptyFields() {
        assertEquals("", BlockedCallCsv.escape(null))
        assertEquals("", BlockedCallCsv.escape(""))
    }
}
