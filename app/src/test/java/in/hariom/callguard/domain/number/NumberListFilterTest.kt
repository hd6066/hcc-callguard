package `in`.hariom.callguard.domain.number

import `in`.hariom.callguard.domain.model.ListSort
import `in`.hariom.callguard.domain.model.NumberEntry
import org.junit.Assert.assertEquals
import org.junit.Test

class NumberListFilterTest {

    private val asha = NumberEntry(1, "+919876543210", "Asha", false, 100)
    private val ravi = NumberEntry(2, "+14155550100", "ravi", false, 300)
    private val unnamed = NumberEntry(3, "+442071234567", "", false, 200)
    private val all = listOf(asha, ravi, unnamed)

    private fun ids(list: List<NumberEntry>) = list.map { it.id }

    @Test
    fun emptyQuery_keepsEverything() {
        assertEquals(3, NumberListFilter.apply(all, "  ", ListSort.NEWEST).size)
    }

    @Test
    fun searchByName_isCaseInsensitive() {
        assertEquals(listOf(2L), ids(NumberListFilter.apply(all, "RAVI", ListSort.NEWEST)))
    }

    @Test
    fun searchByDigits_ignoresFormatting() {
        assertEquals(listOf(1L), ids(NumberListFilter.apply(all, "98765 43", ListSort.NEWEST)))
        assertEquals(listOf(2L), ids(NumberListFilter.apply(all, "(415) 555", ListSort.NEWEST)))
    }

    @Test
    fun noMatch_returnsEmpty() {
        assertEquals(emptyList<Long>(), ids(NumberListFilter.apply(all, "zzz", ListSort.NEWEST)))
    }

    @Test
    fun sortNewestAndOldest_useCreationTime() {
        assertEquals(listOf(2L, 3L, 1L), ids(NumberListFilter.apply(all, "", ListSort.NEWEST)))
        assertEquals(listOf(1L, 3L, 2L), ids(NumberListFilter.apply(all, "", ListSort.OLDEST)))
    }

    @Test
    fun sortByName_putsUnnamedLast() {
        assertEquals(listOf(1L, 2L, 3L), ids(NumberListFilter.apply(all, "", ListSort.NAME)))
    }

    @Test
    fun sortByNumber_isAlphabeticalOnTheCanonicalNumber() {
        assertEquals(listOf(2L, 3L, 1L), ids(NumberListFilter.apply(all, "", ListSort.NUMBER)))
    }
}
