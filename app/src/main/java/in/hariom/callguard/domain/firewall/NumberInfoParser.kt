package `in`.hariom.callguard.domain.firewall

import com.google.i18n.phonenumbers.NumberParseException
import com.google.i18n.phonenumbers.PhoneNumberUtil
import `in`.hariom.callguard.domain.model.NormalizedNumber

/** [callingCode] and [nationalNumber] are null when the number cannot be parsed reliably. */
data class NumberInfo(val callingCode: Int?, val nationalNumber: String?)

object NumberInfoParser {

    private val util: PhoneNumberUtil by lazy { PhoneNumberUtil.getInstance() }

    /**
     * International numbers are parsed as they are. A number without a plus is read as a
     * number of [homeRegion]; without a home region it cannot be placed and is left unparsed.
     */
    fun parse(number: NormalizedNumber.Valid, homeRegion: String?): NumberInfo = try {
        val parsed = if (number.hasPlus) {
            util.parse("+${number.digits}", null)
        } else {
            util.parse(number.digits, homeRegion)
        }
        NumberInfo(parsed.countryCode, util.getNationalSignificantNumber(parsed))
    } catch (error: NumberParseException) {
        NumberInfo(null, null)
    }

    fun callingCodeForRegion(region: String?): Int? {
        if (region.isNullOrBlank()) return null
        val code = util.getCountryCodeForRegion(region)
        return code.takeIf { it > 0 }
    }

    fun isKnownCallingCode(code: Int): Boolean =
        util.getRegionCodeForCountryCode(code) != PhoneNumberUtil.UNKNOWN_REGION
}
