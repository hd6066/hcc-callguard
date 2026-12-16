package `in`.hariom.callguard.data.automation

import `in`.hariom.callguard.data.rules.sameNumber
import `in`.hariom.callguard.database.dao.TemporaryExceptionDao
import `in`.hariom.callguard.database.entity.TemporaryExceptionEntity
import `in`.hariom.callguard.domain.automation.TemporaryException
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.TemporaryExceptionRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class TemporaryExceptionRepositoryImpl @Inject constructor(
    private val dao: TemporaryExceptionDao
) : TemporaryExceptionRepository {

    override fun observeActive(nowMillis: Long): Flow<List<TemporaryException>> =
        dao.observeActive(nowMillis).map { rows ->
            rows.map { TemporaryException(it.id, it.normalizedNumber, it.label.orEmpty(), it.expiresAtMillis) }
        }

    override suspend fun add(rawNumber: String, label: String, durationMillis: Long): SaveResult {
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val now = System.currentTimeMillis()
        val duplicate = dao.findActiveByMatchKey(number.matchKey, now)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) {
            return SaveResult.Duplicate(
                NumberEntry(duplicate.id, duplicate.normalizedNumber, duplicate.label.orEmpty(), false, duplicate.createdAtMillis)
            )
        }
        val id = dao.insert(
            TemporaryExceptionEntity(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null },
                expiresAtMillis = now + durationMillis,
                createdAtMillis = now
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun delete(id: Long) = dao.deleteById(id)

    override suspend fun deleteExpired(nowMillis: Long) = dao.deleteExpired(nowMillis)
}
