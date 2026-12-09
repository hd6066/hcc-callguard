package `in`.hariom.callguard.domain.export

import `in`.hariom.callguard.domain.model.BlockedCall
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

object BlockedCallCsv {

    const val HEADER = "date_time,timestamp_millis,number,contact_name,reason,mode,rule_id,rule_label"

    private const val NEW_LINE = "\r\n"

    fun build(calls: List<BlockedCall>, zone: ZoneId = ZoneId.systemDefault()): String {
        val formatter = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss").withZone(zone)
        val builder = StringBuilder(HEADER).append(NEW_LINE)
        calls.forEach { call ->
            val fields = listOf(
                escape(formatter.format(Instant.ofEpochMilli(call.timestampMillis)), generated = true),
                call.timestampMillis.toString(),
                escape(call.number, generated = true),
                escape(call.contactName),
                escape(call.reason.name, generated = true),
                escape(call.mode.name, generated = true),
                escape(call.ruleId, generated = true),
                escape(call.ruleLabel)
            )
            builder.append(fields.joinToString(",")).append(NEW_LINE)
        }
        return builder.toString()
    }

    /**
     * Quotes fields that need it. Text the user typed (names, rule labels) is also prefixed
     * with an apostrophe when it starts with a character a spreadsheet would treat as a
     * formula. [generated] values are produced by the app and are always safe.
     */
    fun escape(value: String?, generated: Boolean = false): String {
        if (value.isNullOrEmpty()) return ""
        var text: String = value
        if (!generated && text[0] in FORMULA_STARTS) text = "'$text"
        val needsQuotes = text.any { it == ',' || it == '"' || it == '\n' || it == '\r' }
        return if (needsQuotes) "\"" + text.replace("\"", "\"\"") + "\"" else text
    }

    private const val FORMULA_STARTS = "=+-@\t\r"
}
