package `in`.hariom.callguard.domain.firewall

import javax.inject.Inject
import javax.inject.Singleton

/**
 * Remembers recent call times per number, in memory only. Nothing is written to disk, it is
 * lost when the app process ends, and the service only feeds it while a repeated-caller
 * rule is enabled.
 */
@Singleton
class RepeatedCallTracker @Inject constructor() {

    private val lock = Any()
    private val calls = HashMap<String, ArrayDeque<Long>>()

    /** Records a call and returns this number's recent call times, oldest first. */
    fun record(key: String, nowMillis: Long): List<Long> = synchronized(lock) {
        prune(nowMillis)
        val times = calls.getOrPut(key) { ArrayDeque() }
        times.addLast(nowMillis)
        while (times.size > MAX_TIMES_PER_NUMBER) times.removeFirst()
        if (calls.size > MAX_NUMBERS) {
            calls.entries.minByOrNull { it.value.last() }?.let { calls.remove(it.key) }
        }
        times.toList()
    }

    private fun prune(nowMillis: Long) {
        val iterator = calls.entries.iterator()
        while (iterator.hasNext()) {
            val times = iterator.next().value
            while (times.isNotEmpty() && nowMillis - times.first() > RETENTION_MILLIS) {
                times.removeFirst()
            }
            if (times.isEmpty()) iterator.remove()
        }
    }

    private companion object {
        const val RETENTION_MILLIS = 60 * 60_000L
        const val MAX_TIMES_PER_NUMBER = 50
        const val MAX_NUMBERS = 200
    }
}
