package `in`.hariom.callguard.features.lock

import android.os.SystemClock
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.ViewModel
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.security.PinPolicy
import `in`.hariom.callguard.domain.security.VerifyResult
import `in`.hariom.callguard.domain.security.message
import `in`.hariom.callguard.security.AppLockController
import `in`.hariom.callguard.security.BiometricAuthenticator
import javax.inject.Inject
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@HiltViewModel
class LockViewModel @Inject constructor(
    val biometric: BiometricAuthenticator
) : ViewModel()

@Composable
fun LockScreen(
    controller: AppLockController,
    biometricEnabled: Boolean,
    viewModel: LockViewModel = hiltViewModel()
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var pin by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }
    var lockedUntilMillis by remember { mutableStateOf(0L) }
    var secondsLeft by remember { mutableStateOf(0L) }
    var biometricTried by rememberSaveable { mutableStateOf(false) }
    val biometricUsable = biometricEnabled && viewModel.biometric.isAvailable()

    fun showBiometric() {
        viewModel.biometric.authenticate(
            context = context,
            title = "Unlock HCC CALLGUARD",
            negativeText = "Use PIN",
            onSuccess = { controller.markUnlocked() },
            onFallback = { }
        )
    }

    // A lockout from earlier tries survives closing the app.
    LaunchedEffect(Unit) {
        val until = controller.lockedUntil()
        val remaining = until - System.currentTimeMillis()
        if (remaining > 0) {
            lockedUntilMillis = SystemClock.elapsedRealtime() + remaining
        }
    }

    LaunchedEffect(lockedUntilMillis) {
        while (true) {
            val remaining = lockedUntilMillis - SystemClock.elapsedRealtime()
            secondsLeft = if (remaining > 0) (remaining + 999) / 1000 else 0
            if (remaining <= 0) break
            delay(500)
        }
    }

    LaunchedEffect(biometricUsable) {
        if (biometricUsable && !biometricTried) {
            biometricTried = true
            showBiometric()
        }
    }

    fun submit() {
        if (secondsLeft > 0 || pin.length < PinPolicy.MIN_LENGTH) return
        val entered = pin
        scope.launch {
            val result = controller.unlockWithPin(entered)
            pin = ""
            val now = System.currentTimeMillis()
            error = result.message(now)
            val waitUntil = when (result) {
                is VerifyResult.Wrong -> result.lockedUntilMillis
                is VerifyResult.LockedOut -> result.untilMillis
                else -> 0L
            }
            if (waitUntil > now) {
                lockedUntilMillis = SystemClock.elapsedRealtime() + (waitUntil - now)
            }
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background),
        contentAlignment = Alignment.Center
    ) {
        Column(
            modifier = Modifier
                .verticalScroll(rememberScrollState())
                .padding(32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(88.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.primaryContainer),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Filled.Lock,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.size(40.dp)
                )
            }
            Text("HCC CALLGUARD is locked", style = MaterialTheme.typography.headlineMedium)
            Text(
                text = "Call blocking keeps working while the app is locked.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )

            OutlinedTextField(
                value = pin,
                onValueChange = { pin = it.filter { c -> c in '0'..'9' }.take(PinPolicy.MAX_LENGTH) },
                label = { Text("PIN") },
                singleLine = true,
                enabled = secondsLeft == 0L,
                visualTransformation = PasswordVisualTransformation(),
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.NumberPassword,
                    imeAction = ImeAction.Done
                ),
                keyboardActions = KeyboardActions(onDone = { submit() }),
                isError = error != null,
                modifier = Modifier.fillMaxWidth()
            )

            if (secondsLeft > 0) {
                Text(
                    text = "Too many wrong tries. Try again in $secondsLeft seconds.",
                    color = MaterialTheme.colorScheme.error,
                    style = MaterialTheme.typography.bodyMedium
                )
            } else {
                error?.let {
                    Text(text = it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodyMedium)
                }
            }

            Button(
                onClick = { submit() },
                enabled = secondsLeft == 0L && pin.length >= PinPolicy.MIN_LENGTH,
                modifier = Modifier.fillMaxWidth()
            ) { Text("Unlock") }

            if (biometricUsable) {
                OutlinedButton(onClick = { showBiometric() }, modifier = Modifier.fillMaxWidth()) {
                    Text("Use fingerprint or face")
                }
            }
        }
    }
}
