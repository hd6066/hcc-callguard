package `in`.hariom.callguard.features.lists

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ListSort
import `in`.hariom.callguard.domain.model.NumberEntry
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.domain.number.NumberListFilter
import `in`.hariom.callguard.domain.repository.BlockedNumbersRepository
import `in`.hariom.callguard.domain.repository.NumberListRepository
import `in`.hariom.callguard.domain.repository.TrustedNumbersRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class NumberListUiState(
    val entries: List<NumberEntry> = emptyList(),
    val totalCount: Int = 0,
    val sort: ListSort = ListSort.NEWEST
)

abstract class NumberListViewModel(
    private val repository: NumberListRepository
) : ViewModel() {

    private val query = MutableStateFlow("")
    private val sort = MutableStateFlow(ListSort.NEWEST)

    val uiState: StateFlow<NumberListUiState> = combine(
        repository.observeAll(),
        query,
        sort
    ) { all, text, order ->
        NumberListUiState(
            entries = NumberListFilter.apply(all, text, order),
            totalCount = all.size,
            sort = order
        )
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), NumberListUiState())

    fun setQuery(text: String) {
        query.value = text
    }

    fun setSort(order: ListSort) {
        sort.value = order
    }

    suspend fun save(id: Long?, number: String, label: String, isEmergency: Boolean): SaveResult =
        if (id == null) {
            repository.add(number, label, isEmergency)
        } else {
            repository.update(id, number, label, isEmergency)
        }

    fun delete(id: Long) {
        viewModelScope.launch { repository.delete(id) }
    }
}

@HiltViewModel
class WhitelistViewModel @Inject constructor(
    repository: TrustedNumbersRepository
) : NumberListViewModel(repository)

@HiltViewModel
class BlacklistViewModel @Inject constructor(
    repository: BlockedNumbersRepository
) : NumberListViewModel(repository)
