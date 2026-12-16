package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TemporaryExceptionDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberMatch
import `in`.hariom.callguard.domain.repository.NumberRuleRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow

@Singleton
class NumberRuleRepositoryImpl @Inject constructor(
    private val trustedDao: TrustedNumberDao,
    private val blockedDao: BlockedNumberDao,
    private val temporaryDao: TemporaryExceptionDao
) : NumberRuleRepository {

    // The database narrows candidates by a short key; the exact comparison is done here.
    override suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch? =
        blockedDao.findByMatchKey(number.matchKey)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
            ?.let { NumberMatch(it.id, it.label ?: it.normalizedNumber, isEmergency = false) }

    /**
     * Permanent whitelist entries first (an emergency entry wins), then temporary ones that
     * have not expired yet. Temporary entries get a negative id so they never clash.
     */
    override suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch? {
        val matches = trustedDao.findByMatchKey(number.matchKey)
            .filter { sameNumber(it.normalizedNumber, number) }
        val best = matches.firstOrNull { it.isEmergency } ?: matches.firstOrNull()
        if (best != null) return NumberMatch(best.id, best.label ?: best.normalizedNumber, best.isEmergency)

        val temporary = temporaryDao.findActiveByMatchKey(number.matchKey, System.currentTimeMillis())
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
            ?: return null
        return NumberMatch(-temporary.id, temporary.label ?: temporary.normalizedNumber, isEmergency = false)
    }

    override fun observeTrustedCount(): Flow<Int> = trustedDao.observeCount()
}
