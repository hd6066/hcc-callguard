package `in`.hariom.callguard.data.rules

import `in`.hariom.callguard.database.dao.BlockedNumberDao
import `in`.hariom.callguard.database.entity.BlockedNumberEntity
import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

@Singleton
class BlockedNumbersRepositoryImpl @Inject constructor(
    private val dao: BlockedNumberDao
) : BlockedNumbersRepository {

    override fun observeAll(): Flow<List<NumberEntry>> =
        dao.observeAll().map { rows -> rows.map { it.toEntry() } }

    override suspend fun add(rawNumber: String, label: String, isEmergency: Boolean): SaveResult {
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return SaveResult.InvalidNumber
        val duplicate = dao.findByMatchKey(number.matchKey)
            .firstOrNull { sameNumber(it.normalizedNumber, number) }
        if (duplicate != null) return SaveResult.Duplicate(duplicate.toEntry())

        val id = dao.insert(
            BlockedNumberEntity(
                normalizedNumber = number.canonical,
                matchKey = number.matchKey,
                label = label.trim().ifBlank { null },
                createdAtMillis = System.currentTimeMillis()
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
                label = label.trim().ifBlank { null }
            )
        )
        return SaveResult.Saved(id)
    }

    override suspend fun delete(id: Long) = dao.deleteById(id)

    override suspend fun removeNumber(rawNumber: String): Boolean {
        val number = PhoneNumberNormalizer.normalize(rawNumber) as? NormalizedNumber.Valid
            ?: return false
        val matches = dao.findByMatchKey(number.matchKey)
            .filter { sameNumber(it.normalizedNumber, number) }
        matches.forEach { dao.deleteById(it.id) }
        return matches.isNotEmpty()
    }

    private fun BlockedNumberEntity.toEntry() =
        NumberEntry(id, normalizedNumber, label.orEmpty(), isEmergency = false, createdAtMillis)
}
