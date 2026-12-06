package `in`.hariom.callguard.features.splash

import androidx.lifecycle.ViewModel
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.first

@HiltViewModel
class SplashViewModel @Inject constructor(
    private val settings: SettingsRepository
) : ViewModel() {

    suspend fun isOnboardingCompleted(): Boolean = settings.onboardingCompleted.first()
}
