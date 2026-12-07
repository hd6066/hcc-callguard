package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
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
    override suspend fun isBlacklisted(number: NormalizedNumber.Valid): Boolean =
        blockedDao.findByMatchKey(number.matchKey).any { matches(it.normalizedNumber, number) }

    override suspend fun isTrusted(number: NormalizedNumber.Valid): Boolean =
        trustedDao.findByMatchKey(number.matchKey).any { matches(it.normalizedNumber, number) }

    override fun observeTrustedCount(): Flow<Int> = trustedDao.observeCount()

    private fun matches(stored: String, incoming: NormalizedNumber.Valid): Boolean {
        val storedNumber = PhoneNumberNormalizer.normalize(stored) as? NormalizedNumber.Valid
            ?: return false
        return PhoneNumberNormalizer.areSameNumber(storedNumber, incoming)
    }
}
