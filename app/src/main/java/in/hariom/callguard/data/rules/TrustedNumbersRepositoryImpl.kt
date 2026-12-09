package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.TrustedNumberDao
import `in`.hariom.callguard.database.entity.TrustedNumberEntity
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class TrustedNumbersRepositoryImpl @Inject constructor(
    private val dao: TrustedNumberDao
) : TrustedNumbersRepository {

    override fun observeAll(): Flow<List<NumberEntry>> =
        dao.observeAll().map { rows -> rows.map { it.toEntry() } }

    override suspend fun add(rawNumber: String, label: String, isEmergency: Boolean): SaveResult {
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val duplicate = dao.findByMatchKey(number.matchKey)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) return SaveResult.Duplicate(duplicate.toEntry())

        val id = dao.insert(
            TrustedNumberEntity(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null },
                createdAtMillis = System.currentTimeMillis(),
                isEmergency = isEmergency
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun update(
        id: Long,
        rawNumber: String,
        label: String,
        isEmergency: Boolean
    ): SaveResult {
        val current = dao.findById(id) ?: return SaveResult.NotFound
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val duplicate = dao.findByMatchKey(number.matchKey)
            .firstOrNull { it.id != id && sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) return SaveResult.Duplicate(duplicate.toEntry())

        dao.update(
            current.copy(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null },
                isEmergency = isEmergency
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun delete(id: Long) = dao.deleteById(id)

    private fun TrustedNumberEntity.toEntry() =
        NumberEntry(id, normalizedNumber, label.orEmpty(), isEmergency, createdAtMillis)
}
