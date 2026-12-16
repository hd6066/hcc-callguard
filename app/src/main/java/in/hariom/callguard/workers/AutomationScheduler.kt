package `in`.hariom.callguard.workers

import android.content.Context
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import dagger.hilt.android.qualifiers.ApplicationContext
import java.util.concurrent.TimeUnit
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Plans the next automation check with WorkManager. Android decides the exact moment and may
 * delay it, which is why the state is also re-checked at every incoming call and app start.
 */
@Singleton
class AutomationScheduler @Inject constructor(
    @ApplicationContext private val context: Context
) {

    /** Run a check as soon as possible. */
    fun requestReconcile() = enqueueImmediate(WorkManager.getInstance(context))

    /** Run the next check at [atMillis], or after a few hours if nothing is planned. */
    fun scheduleNext(atMillis: Long?, nowMillis: Long = System.currentTimeMillis()) {
        val wanted = (atMillis ?: (nowMillis + MAX_WAIT_MILLIS)) - nowMillis
        val delay = wanted.coerceIn(MIN_WAIT_MILLIS, MAX_WAIT_MILLIS)
        WorkManager.getInstance(context).enqueueUniqueWork(
            NEXT_WORK,
            ExistingWorkPolicy.REPLACE,
            OneTimeWorkRequestBuilder<AutomationWorker>()
                .setInitialDelay(delay, TimeUnit.MILLISECONDS)
                .build()
        )
    }

    companion object {
        private const val IMMEDIATE_WORK = "automation_immediate"
        private const val NEXT_WORK = "automation_next"
        private const val MIN_WAIT_MILLIS = 30_000L
        private const val MAX_WAIT_MILLIS = 6 * 60 * 60 * 1000L

        fun enqueueImmediate(workManager: WorkManager) {
            workManager.enqueueUniqueWork(
                IMMEDIATE_WORK,
                ExistingWorkPolicy.REPLACE,
                OneTimeWorkRequestBuilder<AutomationWorker>().build()
            )
        }
    }
}
