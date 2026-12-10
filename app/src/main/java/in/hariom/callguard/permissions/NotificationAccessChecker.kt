package `in`.hariom.callguard.permissions

import android.content.Context
import androidx.core.app.NotificationManagerCompat
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject
import javax.inject.Singleton

/** Whether the user has turned on Notification access for this app in Android settings. */
@Singleton
class NotificationAccessChecker @Inject constructor(
    @ApplicationContext private val context: Context
) {
    fun isEnabled(): Boolean =
        NotificationManagerCompat.getEnabledListenerPackages(context).contains(context.packageName)
}
