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
