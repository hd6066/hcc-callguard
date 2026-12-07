#!/usr/bin/env bash
# HCC CALLGUARD - in-app updates + signed release workflow.
# Run from the repo root (~/hcc-callguard) after Phase 3 has built successfully.
set -euo pipefail

B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

if [ ! -d "$B/domain/engine" ]; then
  echo "ERROR: Phase 3 files not found. Run this inside ~/hcc-callguard."; exit 1
fi
if [ -d "$B/features/update" ]; then
  echo "ERROR: Updater already applied. Not overwriting."; exit 1
fi
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required (pkg install python)."; exit 1; }

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

PYREP='
import sys
path = sys.argv[1]
spec = sys.stdin.read()
parts = spec.split("\n@@@@\n")
if len(parts) != 2:
    sys.exit("ERROR: bad replacement spec for " + path)
old = parts[0].strip("\n")
new = parts[1].rstrip("\n")
text = open(path).read()
n = text.count(old)
if n != 1:
    sys.exit("ERROR: expected exactly 1 match in " + path + " but found " + str(n) + " for: " + old[:70])
open(path, "w").write(text.replace(old, new))
'
rep() { python3 -c "$PYREP" "$1"; }

# ================================================================ EDITS TO EXISTING FILES
MANIFEST=app/src/main/AndroidManifest.xml

rep $MANIFEST <<'EOF'
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
@@@@
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />

    <!-- Used only when you tap "Check for updates" and install an update.
         The network is never used to screen calls. -->
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />
EOF

rep $MANIFEST <<'EOF'
        <!-- Required for Android to offer the call screening role to this app. -->
@@@@
        <!-- Hands a downloaded update to Android's installer. -->
        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.updates"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/update_file_paths" />
        </provider>

        <!-- Required for Android to offer the call screening role to this app. -->
EOF

rep app/build.gradle.kts <<'EOF'
        versionCode = 4
        versionName = "0.4.0"
@@@@
        // CI passes -PversionCode and -PversionName; local builds use these defaults.
        versionCode = (project.findProperty("versionCode") as? String)?.toIntOrNull() ?: 5
        versionName = (project.findProperty("versionName") as? String) ?: "0.5.0"
EOF

rep app/build.gradle.kts <<'EOF'
    buildTypes {
        release {
            // R8 is configured in proguard-rules.pro and gets enabled in Phase 14.
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
@@@@
    // Signing material comes only from environment variables (GitHub Secrets in CI).
    // Nothing secret is stored in this repository.
    val releaseKeystorePath: String? = System.getenv("KEYSTORE_PATH")
    signingConfigs {
        if (releaseKeystorePath != null) {
            create("release") {
                storeFile = file(releaseKeystorePath)
                storePassword = System.getenv("KEYSTORE_PASSWORD")
                keyAlias = System.getenv("KEY_ALIAS")
                keyPassword = System.getenv("KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            if (releaseKeystorePath != null) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
EOF

rep app/build.gradle.kts <<'EOF'
    testImplementation(libs.junit)
@@@@
    testImplementation(libs.junit)
    testImplementation("org.json:json:20240303")
EOF

rep $B/navigation/Routes.kt <<'EOF'
    const val SETUP = "setup"
@@@@
    const val SETUP = "setup"
    const val UPDATE = "update"
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
import `in`.hariom.callguard.features.splash.SplashScreen
@@@@
import `in`.hariom.callguard.features.splash.SplashScreen
import `in`.hariom.callguard.features.update.AppUpdateScreen
EOF

rep $B/navigation/AppNavHost.kt <<'EOF'
            composable(Routes.ABOUT) { AboutScreen(onBack = goBack) }
@@@@
            composable(Routes.ABOUT) { AboutScreen(onBack = goBack) }
            composable(Routes.UPDATE) { AppUpdateScreen(onBack = goBack) }
EOF

rep $B/features/settings/SettingsScreen.kt <<'EOF'
import androidx.compose.material.icons.filled.Info
@@@@
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.SystemUpdate
EOF

rep $B/features/settings/SettingsScreen.kt <<'EOF'
            NavRow(
                icon = Icons.Filled.Info,
                title = "About",
@@@@
            NavRow(
                icon = Icons.Filled.SystemUpdate,
                title = "App updates",
                subtitle = "Check for a newer version",
                onClick = { onOpenScreen(Routes.UPDATE) }
            )
            NavRow(
                icon = Icons.Filled.Info,
                title = "About",
EOF

# Text that said the app never uses the internet is no longer accurate.
rep $B/features/setup/SetupWizardScreen.kt <<'EOF'
"does not listen to calls and does not declare internet access."
@@@@
"does not listen to calls and never uses the internet to decide about a call."
EOF

rep $B/features/privacy/PrivacySecurityScreen.kt <<'EOF'
text = "This is read from the app's declared permissions.",
@@@@
text = "Internet is used only when you check for or download an app update, " +
                            "never to screen calls.",
EOF

rep README.md <<'EOF'
No internet permission is declared. Library components (for example WorkManager) add a
few standard permissions; the Privacy & Security screen lists the real declared set.
@@@@
Internet access is used only when you tap **Check for updates** in Settings. It is never
used to screen calls and no personal data is sent. Library components (for example
WorkManager) add a few standard permissions; the Privacy & Security screen lists the real
declared set.
EOF

rep README.md <<'EOF'
## Privacy
@@@@
## Releases and in-app updates

Pushing a tag such as `v0.5.1` runs the *Release APK* workflow. It builds a signed,
R8-shrunk APK and publishes it, with `update.json`, as a GitHub Release. In the app,
open Settings, App updates, Check for updates. The app only downloads from this
repository's releases, checks the SHA-256 of the file, and Android itself refuses any
APK that is not signed with the same key.

The signing key lives only in GitHub Secrets (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`,
`KEY_ALIAS`, `KEY_PASSWORD`). Keep a private backup of the keystore: if it is lost,
users must uninstall and reinstall to get updates.

## Privacy
EOF

rep CHANGELOG.md <<'EOF'
## [0.4.0] - Phase 3
@@@@
## [0.5.0] - In-app updates

### Added
- Settings, App updates: check GitHub Releases, download, verify SHA-256 and hand the APK
  to Android's installer. Manual only; there are no background checks.
- INTERNET and REQUEST_INSTALL_PACKAGES permissions, used only for updates.
- Release workflow: signed, R8-shrunk release APK + `update.json` published per version tag.
- Release builds now use R8 (minify and resource shrinking) and read signing material from
  environment variables only.
- Version code and name are injected by CI; local builds use defaults.
- Unit tests for the update manifest parser and version comparison.

## [0.4.0] - Phase 3
EOF

# ================================================================ RESOURCES
w app/src/main/res/xml/update_file_paths.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<paths>
    <cache-path name="updates" path="updates/" />
</paths>
EOF

# ================================================================ DOMAIN
w $B/domain/update/AppUpdateInfo.kt <<'EOF'
package `in`.hariom.callguard.domain.update

data class AppUpdateInfo(
    val versionCode: Long,
    val versionName: String,
    val apkUrl: String,
    val sha256: String,
    val notes: String
) {
    fun isNewerThan(installedVersionCode: Long): Boolean = versionCode > installedVersionCode
}

sealed interface UpdateCheckResult {
    data object UpToDate : UpdateCheckResult
    data class Available(val info: AppUpdateInfo) : UpdateCheckResult
    data class Failed(val message: String) : UpdateCheckResult
}
EOF

w $B/domain/repository/UpdateRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.update.AppUpdateInfo
import `in`.hariom.callguard.domain.update.UpdateCheckResult
import java.io.File

interface UpdateRepository {
    suspend fun check(installedVersionCode: Long): UpdateCheckResult

    /** Downloads the APK and verifies its SHA-256. Throws if the file is damaged. */
    suspend fun download(info: AppUpdateInfo, onProgress: (Float) -> Unit): File
}
EOF

# ================================================================ DATA
w $B/data/update/UpdateConfig.kt <<'EOF'
package `in`.hariom.callguard.data.update

object UpdateConfig {
    /** The newest published release always serves this file. */
    const val MANIFEST_URL =
        "https://github.com/hd6066/hcc-callguard/releases/latest/download/update.json"

    /** Downloads are accepted only from this repository's releases. */
    const val ALLOWED_APK_PREFIX = "https://github.com/hd6066/hcc-callguard/releases/download/"

    const val MAX_MANIFEST_BYTES = 64 * 1024
}
EOF

w $B/data/update/UpdateManifestParser.kt <<'EOF'
package `in`.hariom.callguard.data.update

import `in`.hariom.callguard.domain.update.AppUpdateInfo
import org.json.JSONException
import org.json.JSONObject

object UpdateManifestParser {

    private val SHA256_PATTERN = Regex("^[0-9a-fA-F]{64}$")

    /** Returns null for anything that is not a complete, trustworthy update description. */
    fun parse(json: String): AppUpdateInfo? = try {
        val root = JSONObject(json)
        val versionCode = root.getLong("versionCode")
        val versionName = root.getString("versionName")
        val apkUrl = root.getString("apkUrl")
        val sha256 = root.getString("sha256")
        val notes = root.optString("notes", "")

        val valid = versionCode > 0 &&
            versionName.isNotBlank() &&
            apkUrl.startsWith(UpdateConfig.ALLOWED_APK_PREFIX) &&
            SHA256_PATTERN.matches(sha256)

        if (valid) {
            AppUpdateInfo(versionCode, versionName, apkUrl, sha256.lowercase(), notes)
        } else {
            null
        }
    } catch (error: JSONException) {
        null
    }
}
EOF

w $B/data/update/UpdateRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.update

import android.content.Context
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.domain.repository.UpdateRepository
import `in`.hariom.callguard.domain.update.AppUpdateInfo
import `in`.hariom.callguard.domain.update.UpdateCheckResult
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext

/**
 * Talks only to github.com, only when the user asks. No personal data is sent: the
 * requests carry nothing but a generic User-Agent.
 */
@Singleton
class UpdateRepositoryImpl @Inject constructor(
    @ApplicationContext private val context: Context
) : UpdateRepository {

    override suspend fun check(installedVersionCode: Long): UpdateCheckResult =
        withContext(Dispatchers.IO) {
            try {
                val body = readText(UpdateConfig.MANIFEST_URL)
                val info = UpdateManifestParser.parse(body)
                    ?: return@withContext UpdateCheckResult.Failed("The update information is not valid.")
                if (info.isNewerThan(installedVersionCode)) {
                    UpdateCheckResult.Available(info)
                } else {
                    UpdateCheckResult.UpToDate
                }
            } catch (error: CancellationException) {
                throw error
            } catch (error: FileNotFoundException) {
                UpdateCheckResult.Failed("No update has been published yet.")
            } catch (error: IOException) {
                UpdateCheckResult.Failed("Could not reach GitHub. Check your internet connection.")
            } catch (error: Exception) {
                UpdateCheckResult.Failed("The update check failed.")
            }
        }

    override suspend fun download(info: AppUpdateInfo, onProgress: (Float) -> Unit): File =
        withContext(Dispatchers.IO) {
            val directory = File(context.cacheDir, "updates").apply { mkdirs() }
            directory.listFiles()?.forEach { it.delete() }
            val target = File(directory, "update.apk")

            val connection = open(info.apkUrl)
            try {
                requireOk(connection)
                val total = connection.contentLengthLong
                val digest = MessageDigest.getInstance("SHA-256")

                connection.inputStream.use { input ->
                    target.outputStream().use { output ->
                        val buffer = ByteArray(64 * 1024)
                        var done = 0L
                        while (true) {
                            ensureActive()
                            val read = input.read(buffer)
                            if (read < 0) break
                            output.write(buffer, 0, read)
                            digest.update(buffer, 0, read)
                            done += read
                            if (total > 0) onProgress((done.toFloat() / total).coerceIn(0f, 1f))
                        }
                    }
                }

                val actual = digest.digest().joinToString("") { "%02x".format(it) }
                if (!actual.equals(info.sha256, ignoreCase = true)) {
                    throw IOException("The downloaded file is damaged. Please try again.")
                }
                target
            } catch (error: Exception) {
                target.delete()
                throw error
            } finally {
                connection.disconnect()
            }
        }

    private fun readText(url: String): String {
        val connection = open(url)
        try {
            requireOk(connection)
            if (connection.contentLengthLong > UpdateConfig.MAX_MANIFEST_BYTES) {
                throw IOException("Update information is unexpectedly large.")
            }
            return connection.inputStream.bufferedReader().use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }

    private fun open(url: String): HttpURLConnection {
        require(url.startsWith("https://")) { "Only HTTPS is allowed." }
        return (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 15_000
            readTimeout = 30_000
            instanceFollowRedirects = true
            setRequestProperty("User-Agent", "HCC-CALLGUARD-Updater")
        }
    }

    private fun requireOk(connection: HttpURLConnection) {
        when (val code = connection.responseCode) {
            HttpURLConnection.HTTP_OK -> Unit
            HttpURLConnection.HTTP_NOT_FOUND -> throw FileNotFoundException()
            else -> throw IOException("HTTP $code")
        }
    }
}
EOF

w $B/data/update/ApkInstaller.kt <<'EOF'
package `in`.hariom.callguard.data.update

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.core.content.FileProvider
import dagger.hilt.android.qualifiers.ApplicationContext
import java.io.File
import javax.inject.Inject
import javax.inject.Singleton

/** Hands a verified APK to Android's own installer. The user always confirms. */
@Singleton
class ApkInstaller @Inject constructor(
    @ApplicationContext private val context: Context
) {

    fun canInstall(): Boolean = context.packageManager.canRequestPackageInstalls()

    fun unknownSourcesIntent(): Intent =
        Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${context.packageName}"))

    fun installIntent(apk: File): Intent {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.updates", apk)
        return Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
    }
}
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
import `in`.hariom.callguard.domain.repository.SettingsRepository
@@@@
import `in`.hariom.callguard.data.update.UpdateRepositoryImpl
import `in`.hariom.callguard.domain.repository.SettingsRepository
import `in`.hariom.callguard.domain.repository.UpdateRepository
EOF

rep $B/core/di/RepositoryModule.kt <<'EOF'
    abstract fun bindBlockedCallRepository(impl: BlockedCallRepositoryImpl): BlockedCallRepository
@@@@
    abstract fun bindBlockedCallRepository(impl: BlockedCallRepositoryImpl): BlockedCallRepository

    @Binds
    @Singleton
    abstract fun bindUpdateRepository(impl: UpdateRepositoryImpl): UpdateRepository
EOF

# ================================================================ FEATURE: UPDATE
w $B/features/update/UpdateUiState.kt <<'EOF'
package `in`.hariom.callguard.features.update

import `in`.hariom.callguard.domain.update.AppUpdateInfo
import java.io.File

sealed interface UpdateUiState {
    data object Idle : UpdateUiState
    data object Checking : UpdateUiState
    data object UpToDate : UpdateUiState
    data class Available(val info: AppUpdateInfo) : UpdateUiState
    data class Downloading(val info: AppUpdateInfo, val progress: Float) : UpdateUiState
    data class ReadyToInstall(val info: AppUpdateInfo, val apk: File) : UpdateUiState
    data class Error(val message: String) : UpdateUiState
}
EOF

w $B/features/update/UpdateViewModel.kt <<'EOF'
package `in`.hariom.callguard.features.update

import android.content.Context
import android.content.Intent
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.data.update.ApkInstaller
import `in`.hariom.callguard.domain.repository.UpdateRepository
import `in`.hariom.callguard.domain.update.AppUpdateInfo
import `in`.hariom.callguard.domain.update.UpdateCheckResult
import java.io.File
import javax.inject.Inject
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

@HiltViewModel
class UpdateViewModel @Inject constructor(
    @ApplicationContext context: Context,
    private val repository: UpdateRepository,
    private val installer: ApkInstaller
) : ViewModel() {

    private val packageInfo = context.packageManager.getPackageInfo(context.packageName, 0)
    val installedVersionCode: Long = packageInfo.longVersionCode
    val installedVersionName: String = packageInfo.versionName ?: "Unknown"

    private val _state = MutableStateFlow<UpdateUiState>(UpdateUiState.Idle)
    val state: StateFlow<UpdateUiState> = _state.asStateFlow()

    private var job: Job? = null

    fun check() {
        if (_state.value is UpdateUiState.Checking || _state.value is UpdateUiState.Downloading) return
        job = viewModelScope.launch {
            _state.value = UpdateUiState.Checking
            _state.value = when (val result = repository.check(installedVersionCode)) {
                UpdateCheckResult.UpToDate -> UpdateUiState.UpToDate
                is UpdateCheckResult.Available -> UpdateUiState.Available(result.info)
                is UpdateCheckResult.Failed -> UpdateUiState.Error(result.message)
            }
        }
    }

    fun download(info: AppUpdateInfo) {
        if (_state.value is UpdateUiState.Downloading) return
        job = viewModelScope.launch {
            _state.value = UpdateUiState.Downloading(info, 0f)
            try {
                val apk = repository.download(info) { progress ->
                    _state.value = UpdateUiState.Downloading(info, progress)
                }
                _state.value = UpdateUiState.ReadyToInstall(info, apk)
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                _state.value = UpdateUiState.Error(error.message ?: "The download failed.")
            }
        }
    }

    fun cancelDownload() {
        val current = _state.value
        job?.cancel()
        if (current is UpdateUiState.Downloading) _state.value = UpdateUiState.Available(current.info)
    }

    fun onInstallerUnavailable() {
        _state.value = UpdateUiState.Error("No installer app was found on this device.")
    }

    fun canInstall(): Boolean = installer.canInstall()

    fun unknownSourcesIntent(): Intent = installer.unknownSourcesIntent()

    fun installIntent(apk: File): Intent = installer.installIntent(apk)
}
EOF

w $B/features/update/AppUpdateScreen.kt <<'EOF'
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
EOF

# ================================================================ TESTS
w $T/data/update/UpdateManifestParserTest.kt <<'EOF'
package `in`.hariom.callguard.data.update

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class UpdateManifestParserTest {

    private val sha = "a".repeat(64)
    private val url = "https://github.com/hd6066/hcc-callguard/releases/download/v0.5.1/hcc-callguard.apk"

    private fun json(
        versionCode: String = "7",
        apkUrl: String = url,
        sha256: String = sha
    ) = """
        {"versionCode": $versionCode, "versionName": "0.5.1",
         "apkUrl": "$apkUrl", "sha256": "$sha256", "notes": "Fixes"}
    """.trimIndent()

    @Test
    fun validManifest_isParsed() {
        val info = UpdateManifestParser.parse(json())
        assertNotNull(info)
        assertEquals(7L, info!!.versionCode)
        assertEquals("0.5.1", info.versionName)
        assertEquals("Fixes", info.notes)
    }

    @Test
    fun sha256_isLowercased() {
        val info = UpdateManifestParser.parse(json(sha256 = "A".repeat(64)))
        assertEquals("a".repeat(64), info!!.sha256)
    }

    @Test
    fun downloadFromAnotherHost_isRejected() {
        assertNull(UpdateManifestParser.parse(json(apkUrl = "https://example.com/hcc-callguard.apk")))
        assertNull(
            UpdateManifestParser.parse(
                json(apkUrl = "http://github.com/hd6066/hcc-callguard/releases/download/v1/a.apk")
            )
        )
    }

    @Test
    fun badChecksum_isRejected() {
        assertNull(UpdateManifestParser.parse(json(sha256 = "abc")))
        assertNull(UpdateManifestParser.parse(json(sha256 = "z".repeat(64))))
    }

    @Test
    fun zeroOrMissingVersion_isRejected() {
        assertNull(UpdateManifestParser.parse(json(versionCode = "0")))
        assertNull(UpdateManifestParser.parse("""{"versionName": "1", "apkUrl": "$url", "sha256": "$sha"}"""))
    }

    @Test
    fun garbage_isRejected() {
        assertNull(UpdateManifestParser.parse("not json"))
        assertNull(UpdateManifestParser.parse(""))
    }
}
EOF

w $T/domain/update/AppUpdateInfoTest.kt <<'EOF'
package `in`.hariom.callguard.domain.update

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppUpdateInfoTest {

    private fun info(code: Long) = AppUpdateInfo(code, "1.0", "https://x", "a".repeat(64), "")

    @Test
    fun higherVersionCode_isNewer() {
        assertTrue(info(8).isNewerThan(7))
    }

    @Test
    fun sameOrLowerVersionCode_isNotNewer() {
        assertFalse(info(7).isNewerThan(7))
        assertFalse(info(6).isNewerThan(7))
    }
}
EOF

# ================================================================ RELEASE WORKFLOW
w .github/workflows/release.yml <<'EOF'
name: Release APK

on:
  push:
    tags: ["v*"]
  workflow_dispatch:
    inputs:
      version:
        description: "Version name without the v, for example 0.5.1"
        required: true

permissions:
  contents: write

jobs:
  release:
    runs-on: ubuntu-latest
    timeout-minutes: 40
    env:
      VERSION_CODE: ${{ github.run_number }}
      RAW_VERSION: ${{ inputs.version || github.ref_name }}
    steps:
      - uses: actions/checkout@v4

      - uses: actions/setup-java@v5
        with:
          distribution: temurin
          java-version: "17"

      - uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: "8.10.2"

      - name: Prepare version and signing key
        env:
          KEYSTORE_BASE64: ${{ secrets.KEYSTORE_BASE64 }}
        run: |
          VERSION="${RAW_VERSION#v}"
          echo "VERSION=$VERSION" >> "$GITHUB_ENV"
          if [ -z "$KEYSTORE_BASE64" ]; then
            echo "::error::The KEYSTORE_BASE64 secret is missing."
            exit 1
          fi
          echo "$KEYSTORE_BASE64" | base64 -d > "$RUNNER_TEMP/release.jks"
          echo "KEYSTORE_PATH=$RUNNER_TEMP/release.jks" >> "$GITHUB_ENV"

      - name: Test and build signed release APK
        env:
          KEYSTORE_PASSWORD: ${{ secrets.KEYSTORE_PASSWORD }}
          KEY_ALIAS: ${{ secrets.KEY_ALIAS }}
          KEY_PASSWORD: ${{ secrets.KEY_PASSWORD }}
        run: |
          if [ -f ./gradlew ]; then
            chmod +x ./gradlew
            GRADLE=./gradlew
          else
            GRADLE=gradle
          fi
          $GRADLE --no-daemon testDebugUnitTest assembleRelease \
            -PversionCode="$VERSION_CODE" -PversionName="$VERSION" --stacktrace

      - name: Verify signature and write update info
        run: |
          APK=app/build/outputs/apk/release/app-release.apk
          if [ ! -f "$APK" ]; then
            echo "::error::The signed APK was not produced."
            exit 1
          fi
          APKSIGNER="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)/apksigner"
          "$APKSIGNER" verify --print-certs "$APK"
          mkdir -p dist
          cp "$APK" dist/hcc-callguard.apk
          SHA="$(sha256sum dist/hcc-callguard.apk | cut -d' ' -f1)"
          cat > dist/update.json <<JSON
          {
            "versionCode": $VERSION_CODE,
            "versionName": "$VERSION",
            "apkUrl": "https://github.com/$GITHUB_REPOSITORY/releases/download/v$VERSION/hcc-callguard.apk",
            "sha256": "$SHA",
            "notes": "Build $VERSION_CODE"
          }
          JSON
          cat dist/update.json
          ls -l dist

      - name: Publish GitHub release
        env:
          GH_TOKEN: ${{ github.token }}
        run: |
          gh release create "v$VERSION" dist/hcc-callguard.apk dist/update.json \
            --title "HCC CALLGUARD $VERSION" \
            --notes "Build $VERSION_CODE. In the app: Settings, App updates, Check for updates." \
            --target "$GITHUB_SHA"
EOF

echo
echo "Updater files created. Next: signing key, public repo, commit, push, tag."
