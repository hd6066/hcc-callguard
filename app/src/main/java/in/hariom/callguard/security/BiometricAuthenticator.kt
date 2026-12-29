package `in`.hariom.callguard.security

import android.content.Context
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject
import javax.inject.Singleton

/** Android's own BiometricPrompt. Only strong biometrics are accepted. */
@Singleton
class BiometricAuthenticator @Inject constructor(
    @ApplicationContext private val appContext: Context
) {

    @Suppress("DEPRECATION")
    fun isAvailable(): Boolean {
        val manager = appContext.getSystemService(BiometricManager::class.java) ?: return false
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            manager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG)
        } else {
            manager.canAuthenticate()
        }
        return result == BiometricManager.BIOMETRIC_SUCCESS
    }

    /**
     * Shows the system prompt. [onSuccess] runs when it succeeds; [onFallback] runs when the user
     * chooses the PIN or the prompt ends without success. Call it while the app is on screen.
     */
    fun authenticate(
        context: Context,
        title: String,
        negativeText: String,
        onSuccess: () -> Unit,
        onFallback: () -> Unit
    ) {
        val executor = context.mainExecutor
        val builder = BiometricPrompt.Builder(context)
            .setTitle(title)
            .setNegativeButton(negativeText, executor) { _, _ -> onFallback() }
            .setConfirmationRequired(false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
        }
        builder.build().authenticate(
            CancellationSignal(),
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult?) {
                    onSuccess()
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                    onFallback()
                }
            }
        )
    }
}
