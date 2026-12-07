package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallDecision
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CompletableDeferred

/**
 * Stops one call from being processed twice. The first callback for a call decides; any
 * repeated callback for the same call reuses that decision and records nothing again.
 */
@Singleton
class RecentCallGuard(
    private val ttlMillis: Long,
    private val maxEntries: Int
) {
    @Inject
    constructor() : this(DEFAULT_TTL_MILLIS, DEFAULT_MAX_ENTRIES)

    sealed interface Claim {
        val result: CompletableDeferred<CallDecision>

        class First(override val result: CompletableDeferred<CallDecision>) : Claim
        class Duplicate(override val result: CompletableDeferred<CallDecision>) : Claim
    }

    private class Entry(
        val createdAtMillis: Long,
        val result: CompletableDeferred<CallDecision>
    )

    private val lock = Any()
    private val entries = LinkedHashMap<String, Entry>()

    fun claim(key: String, nowMillis: Long): Claim = synchronized(lock) {
        val iterator = entries.entries.iterator()
        while (iterator.hasNext()) {
            if (nowMillis - iterator.next().value.createdAtMillis > ttlMillis) iterator.remove()
        }

        val existing = entries[key]
        if (existing != null) return@synchronized Claim.Duplicate(existing.result)

        while (entries.size >= maxEntries) {
            entries.remove(entries.keys.first())
        }
        val deferred = CompletableDeferred<CallDecision>()
        entries[key] = Entry(nowMillis, deferred)
        Claim.First(deferred)
    }

    private companion object {
        const val DEFAULT_TTL_MILLIS = 15_000L
        const val DEFAULT_MAX_ENTRIES = 32
    }
}
