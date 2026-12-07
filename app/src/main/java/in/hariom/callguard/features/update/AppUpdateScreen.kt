package `in`.hariom.callguard.features.update

import android.content.ActivityNotFoundException
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.permissions.SettingsIntents
import `in`.hariom.callguard.permissions.startSettingsIntent
import `in`.hariom.callguard.ui.components.OnActivityResume
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold

@Composable
fun AppUpdateScreen(
    onBack: () -> Unit,
    viewModel: UpdateViewModel = hiltViewModel()
) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var canInstall by remember { mutableStateOf(viewModel.canInstall()) }

    // The user may allow installs in Android settings and then come back.
    OnActivityResume { canInstall = viewModel.canInstall() }

    ScreenScaffold(title = "App updates", onBack = onBack) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            InfoCard(
                title = "Installed version",
                body = "${viewModel.installedVersionName} (build ${viewModel.installedVersionCode})"
            )

            when (val current = state) {
                UpdateUiState.Idle -> {
                    Button(onClick = viewModel::check, modifier = Modifier.fillMaxWidth()) {
                        Text("Check for updates")
                    }
                }

                UpdateUiState.Checking -> {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        CircularProgressIndicator(modifier = Modifier.size(24.dp))
                        Text("Checking GitHub...")
                    }
                }

                UpdateUiState.UpToDate -> {
                    InfoCard(title = "You are up to date", body = "This is the newest version.")
                    OutlinedButton(onClick = viewModel::check, modifier = Modifier.fillMaxWidth()) {
                        Text("Check again")
                    }
                }

                is UpdateUiState.Available -> {
                    InfoCard(
                        title = "Version ${current.info.versionName} is available",
                        body = current.info.notes.ifBlank { "Build ${current.info.versionCode}" }
                    )
                    Button(
                        onClick = { viewModel.download(current.info) },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("Download update") }
                }

                is UpdateUiState.Downloading -> {
                    Text("Downloading ${(current.progress * 100).toInt()}%")
                    LinearProgressIndicator(
                        progress = { current.progress },
                        modifier = Modifier.fillMaxWidth()
                    )
                    OutlinedButton(
                        onClick = viewModel::cancelDownload,
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("Cancel") }
                }

                is UpdateUiState.ReadyToInstall -> {
                    if (canInstall) {
                        InfoCard(
                            title = "Ready to install",
                            body = "The download is verified. Android will ask you to confirm."
                        )
                        Button(
                            onClick = {
                                try {
                                    context.startActivity(viewModel.installIntent(current.apk))
                                } catch (error: ActivityNotFoundException) {
                                    viewModel.onInstallerUnavailable()
                                }
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Install update") }
                    } else {
                        InfoCard(
                            title = "Allow installs first",
                            body = "Android needs your permission before HCC CALLGUARD can " +
                                "install an update. Allow it, then come back here."
                        )
                        Button(
                            onClick = {
                                context.startSettingsIntent(
                                    viewModel.unknownSourcesIntent(),
                                    SettingsIntents.appDetails(context)
                                )
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Open install settings") }
                    }
                }

                is UpdateUiState.Error -> {
                    InfoCard(title = "Something went wrong", body = current.message)
                    Button(onClick = viewModel::check, modifier = Modifier.fillMaxWidth()) {
                        Text("Try again")
                    }
                }
            }

            Text(
                text = "Updates are checked only when you tap the button. Only github.com is " +
                    "contacted and no personal data is sent. Downloads are verified, and " +
                    "Android only accepts an update signed with the same key as this app.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
private fun InfoCard(title: String, body: String) {
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleMedium
            )
            Text(
                text = body,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}
