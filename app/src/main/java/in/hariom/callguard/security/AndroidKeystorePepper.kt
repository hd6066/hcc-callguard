package `in`.hariom.callguard.security

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import `in`.hariom.callguard.domain.security.Pepper
import java.security.KeyStore
import javax.crypto.KeyGenerator
import javax.crypto.Mac
import javax.crypto.SecretKey
import javax.inject.Inject
import javax.inject.Singleton

/**
 * A non-exportable HMAC key held by the Android Keystore. The PIN hash is passed through it,
 * so the stored value is useless without this phone's Keystore. If the Keystore cannot be used
 * this throws and the PIN is not set, rather than silently storing a weaker value.
 */
@Singleton
class AndroidKeystorePepper @Inject constructor() : Pepper {

    override fun apply(data: ByteArray): ByteArray {
        val mac = Mac.getInstance(MAC_ALGORITHM)
        mac.init(key())
        return mac.doFinal(data)
    }

    fun deleteKey() {
        try {
            val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
            if (store.containsAlias(ALIAS)) store.deleteEntry(ALIAS)
        } catch (error: Exception) {
            // Nothing to delete or the Keystore is unavailable.
        }
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }

        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_HMAC_SHA256, PROVIDER)
        generator.init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN).build())
        return generator.generateKey()
    }

    private companion object {
        const val PROVIDER = "AndroidKeyStore"
        const val ALIAS = "hcc_callguard_pin_pepper"
        const val MAC_ALGORITHM = "HmacSHA256"
    }
}
