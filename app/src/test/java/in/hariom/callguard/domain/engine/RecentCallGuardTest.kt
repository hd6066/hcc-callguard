package `in`.hariom.callguard.domain.engine

import `in`.hariom.callguard.domain.model.CallAction
import `in`.hariom.callguard.domain.model.CallDecision
import `in`.hariom.callguard.domain.model.DecisionReason
import org.junit.Assert.assertTrue
import org.junit.Test

class RecentCallGuardTest {

    @Test
    fun secondClaimForSameCall_isDuplicate() {
        val guard = RecentCallGuard(ttlMillis = 5_000, maxEntries = 8)
        val first = guard.claim("call-1", 0)
        val second = guard.claim("call-1", 1_000)
        assertTrue(first is RecentCallGuard.Claim.First)
        assertTrue(second is RecentCallGuard.Claim.Duplicate)
    }

    @Test
    fun duplicateSharesTheFirstDecision() {
        val guard = RecentCallGuard(ttlMillis = 5_000, maxEntries = 8)
        val first = guard.claim("call-1", 0)
        val second = guard.claim("call-1", 10)
        val decision = CallDecision(CallAction.BLOCK, DecisionReason.UNSAVED_STRICT)
        first.result.complete(decision)
        assertTrue(second.result.isCompleted)
        assertTrue(second.result.getCompleted() == decision)
    }

    @Test
    fun differentCalls_areIndependent() {
        val guard = RecentCallGuard(ttlMillis = 5_000, maxEntries = 8)
        assertTrue(guard.claim("call-1", 0) is RecentCallGuard.Claim.First)
        assertTrue(guard.claim("call-2", 0) is RecentCallGuard.Claim.First)
    }

    @Test
    fun expiredEntry_canBeClaimedAgain() {
        val guard = RecentCallGuard(ttlMillis = 5_000, maxEntries = 8)
        guard.claim("call-1", 0)
        assertTrue(guard.claim("call-1", 6_000) is RecentCallGuard.Claim.First)
    }

    @Test
    fun oldestEntryIsDropped_whenFull() {
        val guard = RecentCallGuard(ttlMillis = 60_000, maxEntries = 2)
        guard.claim("a", 0)
        guard.claim("b", 1)
        guard.claim("c", 2)
        assertTrue(guard.claim("a", 3) is RecentCallGuard.Claim.First)
    }
}
