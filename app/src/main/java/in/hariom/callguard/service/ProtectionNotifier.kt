package `in`.hariom.callguard.service

import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.MainActivity
import `in`.hariom.callguard.R
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class ProtectionNotifier @Inject constructor(
    @ApplicationContext private val context: Context
) {

    /** Posts a notification only if the user has allowed notifications. Never throws. */
    @SuppressLint("MissingPermission")
    fun notifyProtectionPaused() {
        try {
            val manager = NotificationManagerCompat.from(context)
            if (!manager.areNotificationsEnabled()) return

            context.getSystemService(NotificationManager::class.java)?.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Protection status",
                    NotificationManager.IMPORTANCE_DEFAULT
                )
            )

            val openApp = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_shield)
                .setContentTitle("Strict protection is paused")
                .setContentText("Contacts access is off, so calls are being allowed.")
                .setContentIntent(openApp)
                .setAutoCancel(true)
                .build()
            manager.notify(NOTIFICATION_ID, notification)
        } catch (error: SecurityException) {
            // Notifications not permitted; the in-app notice still shows the problem.
        }
    }

    private companion object {
        const val CHANNEL_ID = "protection_status"
        const val NOTIFICATION_ID = 1001
    }
}
