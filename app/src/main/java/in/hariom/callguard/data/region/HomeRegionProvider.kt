package `in`.hariom.callguard.data.region

import android.content.Context
import android.telephony.TelephonyManager
import dagger.hilt.android.qualifiers.ApplicationContext
import java.util.Locale
import javax.inject.Inject
import javax.inject.Singleton

/**
 * The user's home country as a two-letter region such as "IN". Taken from the SIM, then the
 * mobile network, then the phone's language settings. None of these needs a permission.
 */
@Singleton
class HomeRegionProvider @Inject constructor(
    @ApplicationContext private val context: Context
) {

    fun region(): String? {
        val telephony = context.getSystemService(TelephonyManager::class.java)
        val candidates = listOf(
            telephony?.simCountryIso,
            telephony?.networkCountryIso,
            Locale.getDefault().country
        )
        return candidates
            .firstOrNull { !it.isNullOrBlank() && it.length == 2 }
            ?.uppercase(Locale.ROOT)
    }
}
