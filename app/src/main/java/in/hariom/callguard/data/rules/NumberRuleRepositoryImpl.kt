package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.BlockedNumberDao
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
    private val blockedDao: BlockedNumberDao
) : NumberRuleRepository {

    // The database narrows candidates by a short key; the exact comparison is done here.
    override suspend fun findBlocked(number: NormalizedNumber.Valid): NumberMatch? =
        blockedDao.findByMatchKey(number.matchKey)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
            ?.let { NumberMatch(it.id, it.label ?: it.normalizedNumber, isEmergency = false) }

    override suspend fun findTrusted(number: NormalizedNumber.Valid): NumberMatch? {
        val matches = trustedDao.findByMatchKey(number.matchKey)
            .filter { sameNumber(it.normalizedNumber, number) }
        val best = matches.firstOrNull { it.isEmergency } ?: matches.firstOrNull() ?: return null
        return NumberMatch(best.id, best.label ?: best.normalizedNumber, best.isEmergency)
    }

    override fun observeTrustedCount(): Flow<Int> = trustedDao.observeCount()
}
