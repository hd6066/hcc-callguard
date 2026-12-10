package `in`.hariom.callguard.permissions

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings

object SettingsIntents {

    fun appDetails(context: Context): Intent =
        Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", context.packageName, null)
        )

    fun defaultApps(): Intent = Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS)

    fun notificationListenerSettings(): Intent =
        Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
}

/** Opens a settings screen; falls back, and never crashes if the screen does not exist. */
fun Context.startSettingsIntent(primary: Intent, fallback: Intent? = null) {
    try {
        startActivity(primary)
    } catch (error: ActivityNotFoundException) {
        if (fallback != null) {
            try {
                startActivity(fallback)
            } catch (fallbackError: ActivityNotFoundException) {
                // No settings screen available on this device.
            }
        }
    }
}
