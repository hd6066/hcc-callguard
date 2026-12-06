#!/usr/bin/env bash
# HCC CALLGUARD - Phase 0 generator. Run from the repo root (~/hcc-callguard).
set -euo pipefail

if [ ! -d .git ]; then
  echo "ERROR: run this inside the git repo (cd ~/hcc-callguard)."; exit 1
fi
if [ -d app ] || [ -f settings.gradle.kts ]; then
  echo "ERROR: project files already exist. Not overwriting anything."; exit 1
fi

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }
B=app/src/main/java/in/hariom/callguard
T=app/src/test/java/in/hariom/callguard

# ---------------------------------------------------------------- Gradle
w settings.gradle.kts <<'EOF'
pluginManagement {
    repositories {
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "hcc-callguard"
include(":app")
EOF

w build.gradle.kts <<'EOF'
plugins {
    alias(libs.plugins.android.application) apply false
    alias(libs.plugins.kotlin.android) apply false
    alias(libs.plugins.kotlin.compose) apply false
    alias(libs.plugins.ksp) apply false
    alias(libs.plugins.hilt) apply false
}
EOF

w gradle.properties <<'EOF'
org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8
org.gradle.caching=true
android.useAndroidX=true
android.nonTransitiveRClass=true
kotlin.code.style=official
EOF

w gradle/libs.versions.toml <<'EOF'
[versions]
agp = "8.7.3"
kotlin = "2.0.21"
ksp = "2.0.21-1.0.28"
hilt = "2.52"
hiltAndroidx = "1.2.0"
composeBom = "2024.10.01"
activityCompose = "1.9.3"
coreKtx = "1.15.0"
lifecycle = "2.8.7"
navigation = "2.8.4"
room = "2.6.1"
datastore = "1.1.1"
work = "2.9.1"
junit = "4.13.2"

[libraries]
androidx-core-ktx = { group = "androidx.core", name = "core-ktx", version.ref = "coreKtx" }
androidx-activity-compose = { group = "androidx.activity", name = "activity-compose", version.ref = "activityCompose" }
androidx-lifecycle-runtime-ktx = { group = "androidx.lifecycle", name = "lifecycle-runtime-ktx", version.ref = "lifecycle" }
androidx-lifecycle-runtime-compose = { group = "androidx.lifecycle", name = "lifecycle-runtime-compose", version.ref = "lifecycle" }
compose-bom = { group = "androidx.compose", name = "bom", version.ref = "composeBom" }
compose-ui = { group = "androidx.compose.ui", name = "ui" }
compose-ui-graphics = { group = "androidx.compose.ui", name = "ui-graphics" }
compose-material3 = { group = "androidx.compose.material3", name = "material3" }
androidx-navigation-compose = { group = "androidx.navigation", name = "navigation-compose", version.ref = "navigation" }
hilt-android = { group = "com.google.dagger", name = "hilt-android", version.ref = "hilt" }
hilt-compiler = { group = "com.google.dagger", name = "hilt-compiler", version.ref = "hilt" }
androidx-hilt-navigation-compose = { group = "androidx.hilt", name = "hilt-navigation-compose", version.ref = "hiltAndroidx" }
androidx-hilt-work = { group = "androidx.hilt", name = "hilt-work", version.ref = "hiltAndroidx" }
androidx-hilt-compiler = { group = "androidx.hilt", name = "hilt-compiler", version.ref = "hiltAndroidx" }
androidx-room-runtime = { group = "androidx.room", name = "room-runtime", version.ref = "room" }
androidx-room-ktx = { group = "androidx.room", name = "room-ktx", version.ref = "room" }
androidx-room-compiler = { group = "androidx.room", name = "room-compiler", version.ref = "room" }
androidx-datastore-preferences = { group = "androidx.datastore", name = "datastore-preferences", version.ref = "datastore" }
androidx-work-runtime-ktx = { group = "androidx.work", name = "work-runtime-ktx", version.ref = "work" }
junit = { group = "junit", name = "junit", version.ref = "junit" }

[plugins]
android-application = { id = "com.android.application", version.ref = "agp" }
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
kotlin-compose = { id = "org.jetbrains.kotlin.plugin.compose", version.ref = "kotlin" }
ksp = { id = "com.google.devtools.ksp", version.ref = "ksp" }
hilt = { id = "com.google.dagger.hilt.android", version.ref = "hilt" }
EOF

w app/build.gradle.kts <<'EOF'
plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.ksp)
    alias(libs.plugins.hilt)
}

android {
    namespace = "in.hariom.callguard"
    compileSdk = 35

    defaultConfig {
        applicationId = "in.hariom.callguard"
        minSdk = 29
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"
    }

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

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
    }
    packaging {
        resources.excludes += "/META-INF/{AL2.0,LGPL2.1}"
    }
}

ksp {
    arg("room.schemaLocation", "$projectDir/schemas")
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.lifecycle.runtime.compose)

    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.graphics)
    implementation(libs.compose.material3)
    implementation(libs.androidx.navigation.compose)

    implementation(libs.hilt.android)
    ksp(libs.hilt.compiler)
    implementation(libs.androidx.hilt.navigation.compose)
    implementation(libs.androidx.hilt.work)
    ksp(libs.androidx.hilt.compiler)

    implementation(libs.androidx.room.runtime)
    implementation(libs.androidx.room.ktx)
    ksp(libs.androidx.room.compiler)

    implementation(libs.androidx.datastore.preferences)
    implementation(libs.androidx.work.runtime.ktx)

    testImplementation(libs.junit)
}
EOF

w app/proguard-rules.pro <<'EOF'
# HCC CALLGUARD - R8 / ProGuard rules.
# R8 stays disabled until Phase 14; these rules are the baseline.

-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-keepattributes SourceFile, LineNumberTable
-renamesourcefileattribute SourceFile

# Hilt, Room, WorkManager and Compose ship their own consumer rules.
# Components declared in AndroidManifest.xml are kept automatically by AGP.
# Phase 3+: add rules here only if release testing shows a need.
EOF

# ---------------------------------------------------------------- Manifest + resources
w app/src/main/AndroidManifest.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">

    <!-- Phase 0: no permissions are requested. -->

    <application
        android:name=".CallGuardApp"
        android:allowBackup="false"
        android:icon="@mipmap/ic_launcher"
        android:roundIcon="@mipmap/ic_launcher_round"
        android:label="@string/app_name"
        android:supportsRtl="true"
        android:theme="@style/Theme.CallGuard">

        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>

        <!-- WorkManager is initialised by CallGuardApp (Hilt worker factory). -->
        <provider
            android:name="androidx.startup.InitializationProvider"
            android:authorities="${applicationId}.androidx-startup"
            android:exported="false"
            tools:node="merge">
            <meta-data
                android:name="androidx.work.WorkManagerInitializer"
                android:value="androidx.startup"
                tools:node="remove" />
        </provider>
    </application>
</manifest>
EOF

w app/src/main/res/values/strings.xml <<'EOF'
<resources>
    <string name="app_name">HCC CALLGUARD</string>
    <string name="home_subtitle">Offline-first call protection</string>
    <string name="home_notice_title">Foundation build</string>
    <string name="home_notice_body">This is the Phase 0 project foundation. Call blocking is not implemented yet, so no calls are screened or blocked.</string>
    <string name="theme_label">Appearance</string>
    <string name="theme_system">System</string>
    <string name="theme_dark">Dark</string>
    <string name="theme_light">Light</string>
</resources>
EOF

w app/src/main/res/values/colors.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#0B1230</color>
    <color name="window_background_light">#F6F8FD</color>
    <color name="window_background_dark">#070B16</color>
</resources>
EOF

w app/src/main/res/values/themes.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="Theme.CallGuard" parent="android:Theme.Material.Light.NoActionBar">
        <item name="android:windowBackground">@color/window_background_light</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
    </style>
</resources>
EOF

w app/src/main/res/values-night/themes.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="Theme.CallGuard" parent="android:Theme.Material.NoActionBar">
        <item name="android:windowBackground">@color/window_background_dark</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
    </style>
</resources>
EOF

w app/src/main/res/drawable/ic_launcher_foreground.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path
        android:fillColor="#FF7C9CFF"
        android:pathData="M54,30 L72,37 L72,52 C72,63 64,72 54,76 C44,72 36,63 36,52 L36,37 Z" />
</vector>
EOF

w app/src/main/res/mipmap-anydpi/ic_launcher.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
EOF

w app/src/main/res/mipmap-anydpi/ic_launcher_round.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
EOF

# ---------------------------------------------------------------- Kotlin: app entry
w $B/CallGuardApp.kt <<'EOF'
package `in`.hariom.callguard

import android.app.Application
import androidx.hilt.work.HiltWorkerFactory
import androidx.work.Configuration
import dagger.hilt.android.HiltAndroidApp
import javax.inject.Inject

@HiltAndroidApp
class CallGuardApp : Application(), Configuration.Provider {

    @Inject
    lateinit var workerFactory: HiltWorkerFactory

    override val workManagerConfiguration: Configuration
        get() = Configuration.Builder()
            .setWorkerFactory(workerFactory)
            .build()
}
EOF

w $B/MainActivity.kt <<'EOF'
package `in`.hariom.callguard

import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dagger.hilt.android.AndroidEntryPoint
import `in`.hariom.callguard.navigation.AppNavHost
import `in`.hariom.callguard.ui.MainViewModel
import `in`.hariom.callguard.ui.theme.CallGuardTheme
import `in`.hariom.callguard.ui.theme.useDarkTheme

@AndroidEntryPoint
class MainActivity : ComponentActivity() {

    private val viewModel: MainViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            val themeMode by viewModel.themeMode.collectAsStateWithLifecycle()
            val darkTheme = themeMode.useDarkTheme()

            DisposableEffect(darkTheme) {
                enableEdgeToEdge(
                    statusBarStyle = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { darkTheme },
                    navigationBarStyle = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { darkTheme }
                )
                onDispose { }
            }

            CallGuardTheme(themeMode = themeMode) {
                AppNavHost(
                    themeMode = themeMode,
                    onThemeModeChange = viewModel::setThemeMode
                )
            }
        }
    }
}
EOF

# ---------------------------------------------------------------- domain
w $B/domain/model/ThemeMode.kt <<'EOF'
package `in`.hariom.callguard.domain.model

enum class ThemeMode {
    SYSTEM,
    DARK,
    LIGHT;

    companion object {
        /** Unknown or missing values fall back to [SYSTEM]. */
        fun fromName(name: String?): ThemeMode =
            entries.firstOrNull { it.name == name } ?: SYSTEM
    }
}
EOF

w $B/domain/repository/SettingsRepository.kt <<'EOF'
package `in`.hariom.callguard.domain.repository

import `in`.hariom.callguard.domain.model.ThemeMode
import kotlinx.coroutines.flow.Flow

interface SettingsRepository {
    val themeMode: Flow<ThemeMode>
    suspend fun setThemeMode(mode: ThemeMode)
}
EOF

# ---------------------------------------------------------------- data
w $B/data/settings/SettingsRepositoryImpl.kt <<'EOF'
package `in`.hariom.callguard.data.settings

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.domain.repository.SettingsRepository
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.map

@Singleton
class SettingsRepositoryImpl @Inject constructor(
    private val dataStore: DataStore<Preferences>
) : SettingsRepository {

    override val themeMode: Flow<ThemeMode> = dataStore.data
        .catch { error ->
            if (error is IOException) emit(emptyPreferences()) else throw error
        }
        .map { prefs -> ThemeMode.fromName(prefs[KEY_THEME_MODE]) }

    override suspend fun setThemeMode(mode: ThemeMode) {
        dataStore.edit { prefs -> prefs[KEY_THEME_MODE] = mode.name }
    }

    private companion object {
        val KEY_THEME_MODE = stringPreferencesKey("theme_mode")
    }
}
EOF

# ---------------------------------------------------------------- database
w $B/database/entity/AppMetaEntity.kt <<'EOF'
package `in`.hariom.callguard.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.PrimaryKey

/**
 * Minimal key/value table that gives Room a valid schema (version 1).
 * Feature tables (rules, history, schedules) arrive in later phases
 * through explicit, backward-compatible migrations.
 */
@Entity(tableName = "app_meta")
data class AppMetaEntity(
    @PrimaryKey
    @ColumnInfo(name = "meta_key")
    val metaKey: String,
    @ColumnInfo(name = "meta_value")
    val metaValue: String
)
EOF

w $B/database/dao/AppMetaDao.kt <<'EOF'
package `in`.hariom.callguard.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import `in`.hariom.callguard.database.entity.AppMetaEntity

@Dao
interface AppMetaDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(entity: AppMetaEntity)

    @Query("SELECT meta_value FROM app_meta WHERE meta_key = :key LIMIT 1")
    suspend fun get(key: String): String?
}
EOF

w $B/database/CallGuardDatabase.kt <<'EOF'
package `in`.hariom.callguard.database

import androidx.room.Database
import androidx.room.RoomDatabase
import `in`.hariom.callguard.database.dao.AppMetaDao
import `in`.hariom.callguard.database.entity.AppMetaEntity

@Database(
    entities = [AppMetaEntity::class],
    version = 1,
    exportSchema = true
)
abstract class CallGuardDatabase : RoomDatabase() {
    abstract fun appMetaDao(): AppMetaDao

    companion object {
        const val NAME = "hcc_callguard.db"
    }
}
EOF

# ---------------------------------------------------------------- core / DI
w $B/core/di/DataStoreModule.kt <<'EOF'
package `in`.hariom.callguard.core.di

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.preferencesDataStore
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

private val Context.settingsDataStore: DataStore<Preferences> by preferencesDataStore(name = "hcc_settings")

@Module
@InstallIn(SingletonComponent::class)
object DataStoreModule {

    @Provides
    @Singleton
    fun provideSettingsDataStore(@ApplicationContext context: Context): DataStore<Preferences> =
        context.settingsDataStore
}
EOF

w $B/core/di/DatabaseModule.kt <<'EOF'
package `in`.hariom.callguard.core.di

import android.content.Context
import androidx.room.Room
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import `in`.hariom.callguard.database.CallGuardDatabase
import `in`.hariom.callguard.database.dao.AppMetaDao
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object DatabaseModule {

    // No destructive fallback: schema changes must ship real migrations.
    @Provides
    @Singleton
    fun provideDatabase(@ApplicationContext context: Context): CallGuardDatabase =
        Room.databaseBuilder(context, CallGuardDatabase::class.java, CallGuardDatabase.NAME)
            .build()

    @Provides
    fun provideAppMetaDao(database: CallGuardDatabase): AppMetaDao = database.appMetaDao()
}
EOF

w $B/core/di/RepositoryModule.kt <<'EOF'
package `in`.hariom.callguard.core.di

import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import `in`.hariom.callguard.data.settings.SettingsRepositoryImpl
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
abstract class RepositoryModule {

    @Binds
    @Singleton
    abstract fun bindSettingsRepository(impl: SettingsRepositoryImpl): SettingsRepository
}
EOF

# ---------------------------------------------------------------- ui
w $B/ui/MainViewModel.kt <<'EOF'
package `in`.hariom.callguard.ui

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dagger.hilt.android.lifecycle.HiltViewModel
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.domain.repository.SettingsRepository
import javax.inject.Inject
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@HiltViewModel
class MainViewModel @Inject constructor(
    private val settings: SettingsRepository
) : ViewModel() {

    val themeMode: StateFlow<ThemeMode> = settings.themeMode.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = ThemeMode.SYSTEM
    )

    fun setThemeMode(mode: ThemeMode) {
        viewModelScope.launch { settings.setThemeMode(mode) }
    }
}
EOF

w $B/ui/theme/Color.kt <<'EOF'
package `in`.hariom.callguard.ui.theme

import androidx.compose.ui.graphics.Color

// Premium dark: navy / near-black with blue and purple accents.
val NavyBlack = Color(0xFF070B16)
val NavySurface = Color(0xFF0E1426)
val NavySurfaceVariant = Color(0xFF1A2238)
val AccentBlueDark = Color(0xFF7C9CFF)
val AccentPurpleDark = Color(0xFFB59CFF)

// Premium light.
val CloudWhite = Color(0xFFF6F8FD)
val LightSurfaceVariant = Color(0xFFE6EAF6)
val AccentBlueLight = Color(0xFF2F5BFF)
val AccentPurpleLight = Color(0xFF6D4AFF)
EOF

w $B/ui/theme/Type.kt <<'EOF'
package `in`.hariom.callguard.ui.theme

import androidx.compose.material3.Typography
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

val CallGuardTypography = Typography(
    headlineMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 28.sp,
        lineHeight = 34.sp
    ),
    titleMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 16.sp,
        lineHeight = 22.sp
    ),
    bodyLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Normal,
        fontSize = 16.sp,
        lineHeight = 24.sp
    ),
    bodyMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Normal,
        fontSize = 14.sp,
        lineHeight = 20.sp
    )
)
EOF

w $B/ui/theme/Theme.kt <<'EOF'
package `in`.hariom.callguard.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import `in`.hariom.callguard.domain.model.ThemeMode

private val DarkColors = darkColorScheme(
    primary = AccentBlueDark,
    onPrimary = Color(0xFF04102E),
    primaryContainer = Color(0xFF1B2F6B),
    onPrimaryContainer = Color(0xFFDCE5FF),
    secondary = AccentPurpleDark,
    onSecondary = Color(0xFF1E0B52),
    secondaryContainer = Color(0xFF3A2A7A),
    onSecondaryContainer = Color(0xFFE8DEFF),
    background = NavyBlack,
    onBackground = Color(0xFFE6E9F5),
    surface = NavySurface,
    onSurface = Color(0xFFE6E9F5),
    surfaceVariant = NavySurfaceVariant,
    onSurfaceVariant = Color(0xFFB4BCD6),
    outline = Color(0xFF59627F)
)

private val LightColors = lightColorScheme(
    primary = AccentBlueLight,
    onPrimary = Color.White,
    primaryContainer = Color(0xFFDCE5FF),
    onPrimaryContainer = Color(0xFF001A63),
    secondary = AccentPurpleLight,
    onSecondary = Color.White,
    secondaryContainer = Color(0xFFE8DEFF),
    onSecondaryContainer = Color(0xFF22005C),
    background = CloudWhite,
    onBackground = Color(0xFF12172A),
    surface = Color.White,
    onSurface = Color(0xFF12172A),
    surfaceVariant = LightSurfaceVariant,
    onSurfaceVariant = Color(0xFF444B66),
    outline = Color(0xFF747B96)
)

@Composable
fun ThemeMode.useDarkTheme(): Boolean = when (this) {
    ThemeMode.SYSTEM -> isSystemInDarkTheme()
    ThemeMode.DARK -> true
    ThemeMode.LIGHT -> false
}

@Composable
fun CallGuardTheme(
    themeMode: ThemeMode = ThemeMode.SYSTEM,
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = if (themeMode.useDarkTheme()) DarkColors else LightColors,
        typography = CallGuardTypography,
        content = content
    )
}
EOF

# ---------------------------------------------------------------- navigation + features
w $B/navigation/Routes.kt <<'EOF'
package `in`.hariom.callguard.navigation

object Routes {
    const val HOME = "home"
}
EOF

w $B/navigation/AppNavHost.kt <<'EOF'
package `in`.hariom.callguard.navigation

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import `in`.hariom.callguard.domain.model.ThemeMode
import `in`.hariom.callguard.features.home.HomeScreen

@Composable
fun AppNavHost(
    themeMode: ThemeMode,
    onThemeModeChange: (ThemeMode) -> Unit,
    modifier: Modifier = Modifier,
    navController: NavHostController = rememberNavController()
) {
    NavHost(
        navController = navController,
        startDestination = Routes.HOME,
        modifier = modifier
    ) {
        composable(Routes.HOME) {
            HomeScreen(
                themeMode = themeMode,
                onThemeModeChange = onThemeModeChange
            )
        }
    }
}
EOF

w $B/features/home/HomeScreen.kt <<'EOF'
package `in`.hariom.callguard.features.home

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.R
import `in`.hariom.callguard.domain.model.ThemeMode

@Composable
fun HomeScreen(
    themeMode: ThemeMode,
    onThemeModeChange: (ThemeMode) -> Unit,
    modifier: Modifier = Modifier
) {
    Scaffold(
        modifier = modifier.fillMaxSize(),
        containerColor = MaterialTheme.colorScheme.background
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .padding(innerPadding)
                .padding(24.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Text(
                text = stringResource(R.string.app_name),
                style = MaterialTheme.typography.headlineMedium,
                color = MaterialTheme.colorScheme.primary
            )
            Text(
                text = stringResource(R.string.home_subtitle),
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            Card(
                modifier = Modifier.fillMaxWidth(),
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.surfaceVariant
                )
            ) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(
                        text = stringResource(R.string.home_notice_title),
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    Text(
                        text = stringResource(R.string.home_notice_body),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
            Text(
                text = stringResource(R.string.theme_label),
                style = MaterialTheme.typography.titleMedium,
                color = MaterialTheme.colorScheme.onBackground
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                ThemeOption(ThemeMode.SYSTEM, R.string.theme_system, themeMode, onThemeModeChange)
                ThemeOption(ThemeMode.DARK, R.string.theme_dark, themeMode, onThemeModeChange)
                ThemeOption(ThemeMode.LIGHT, R.string.theme_light, themeMode, onThemeModeChange)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ThemeOption(
    option: ThemeMode,
    labelRes: Int,
    selected: ThemeMode,
    onSelect: (ThemeMode) -> Unit
) {
    FilterChip(
        selected = option == selected,
        onClick = { onSelect(option) },
        label = { Text(stringResource(labelRes)) }
    )
}
EOF

# ---------------------------------------------------------------- tests
w $T/domain/model/ThemeModeTest.kt <<'EOF'
package `in`.hariom.callguard.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ThemeModeTest {

    @Test
    fun fromName_returnsMatchingMode() {
        assertEquals(ThemeMode.DARK, ThemeMode.fromName("DARK"))
        assertEquals(ThemeMode.LIGHT, ThemeMode.fromName("LIGHT"))
        assertEquals(ThemeMode.SYSTEM, ThemeMode.fromName("SYSTEM"))
    }

    @Test
    fun fromName_nullFallsBackToSystem() {
        assertEquals(ThemeMode.SYSTEM, ThemeMode.fromName(null))
    }

    @Test
    fun fromName_unknownValueFallsBackToSystem() {
        assertEquals(ThemeMode.SYSTEM, ThemeMode.fromName("PURPLE"))
        assertEquals(ThemeMode.SYSTEM, ThemeMode.fromName("dark"))
    }
}
EOF

# ---------------------------------------------------------------- placeholder packages (filled in later phases)
for d in service permissions security workers; do
  mkdir -p "$B/$d"
  : > "$B/$d/.gitkeep"
done

# ---------------------------------------------------------------- CI
w .github/workflows/android-debug.yml <<'EOF'
name: Android Debug APK

on:
  push:
    branches: [main]
  pull_request:
  workflow_dispatch:

permissions:
  contents: read

jobs:
  build:
    runs-on: ubuntu-latest
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@v4

      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: "17"

      - uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: "8.10.2"

      - name: Unit tests and debug build
        run: |
          if [ -f ./gradlew ]; then
            chmod +x ./gradlew
            ./gradlew --no-daemon testDebugUnitTest assembleDebug --stacktrace
          else
            gradle --no-daemon testDebugUnitTest assembleDebug --stacktrace
          fi

      - uses: actions/upload-artifact@v4
        with:
          name: hcc-callguard-debug-apk
          path: app/build/outputs/apk/debug/*.apk
          if-no-files-found: error
EOF

# ---------------------------------------------------------------- docs + gitignore
w .gitignore <<'EOF'
*.iml
.gradle/
build/
local.properties
.idea/
.DS_Store
captures/
.externalNativeBuild/
.cxx/

# Never commit signing material or build outputs
*.jks
*.keystore
keystore.properties
*.apk
*.aab
google-services.json
EOF

w README.md <<'EOF'
# HCC CALLGUARD

Premium, offline-first Android call-blocking app.

- Package: `in.hariom.callguard`
- Min SDK 29, target SDK 35
- Kotlin, Jetpack Compose, Material 3
- MVVM + Clean Architecture, Hilt, Room, DataStore, WorkManager, Navigation Compose

## Status

**Phase 0: project foundation.** The app launches and shows a foundation screen
with a persisted theme selector. **Call blocking is not implemented yet.**
No permissions are requested.

## Structure

```
app/src/main/java/in/hariom/callguard/
  core/         DI modules
  data/         repository implementations (DataStore)
  domain/       models and repository interfaces
  database/     Room database, entities, DAOs
  navigation/   routes and NavHost
  ui/           theme and shared view models
  features/     feature screens
  service/ permissions/ security/ workers/   reserved for later phases
```

## Build

Debug APK through GitHub Actions: push to `main`, then download the
`hcc-callguard-debug-apk` artifact from the workflow run.

Local build (needs JDK 17 and the Android SDK):

```
./gradlew testDebugUnitTest assembleDebug
```

## Privacy

No network code, no analytics, no contact or call data leaves the device.
No signing keys are stored in this repository.
EOF

w CHANGELOG.md <<'EOF'
# Changelog

All notable changes are documented here. Format based on Keep a Changelog.

## [0.1.0] - Phase 0

### Added
- Android project foundation (Kotlin, Compose, Material 3, Gradle Kotlin DSL, min SDK 29).
- Hilt dependency injection, Room database (schema v1), DataStore, WorkManager and Navigation Compose foundations.
- Dark / Light / System theme foundation with a persisted selection.
- Clean-architecture package layout.
- R8/ProGuard baseline rules (R8 disabled until Phase 14).
- GitHub Actions debug APK workflow.
- Unit test for theme-mode parsing.

### Not included
- Call blocking, permissions and call screening (later phases).
EOF

echo
echo "Phase 0 files created. Next: generate the Gradle wrapper, then commit and push."
EOF_MARKER_UNUSED=1
