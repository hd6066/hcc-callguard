package `in`.hariom.callguard.workers

import android.content.Context
import androidx.hilt.work.HiltWorker
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import dagger.assisted.Assisted
import dagger.assisted.AssistedInject
import `in`.hariom.callguard.domain.automation.AutomationReconciler
import kotlinx.coroutines.CancellationException

@HiltWorker
class AutomationWorker @AssistedInject constructor(
    @Assisted appContext: Context,
    @Assisted params: WorkerParameters,
    private val reconciler: AutomationReconciler,
    private val scheduler: AutomationScheduler
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result = try {
        val result = reconciler.reconcile()
        scheduler.scheduleNext(result.nextBoundaryMillis)
        Result.success()
    } catch (error: CancellationException) {
        throw error
    } catch (error: Exception) {
        Result.retry()
    }
}
