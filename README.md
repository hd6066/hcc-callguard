# HCC CALLGUARD

Premium, offline-first Android call-blocking app.

- Package: `in.hariom.callguard`
- Min SDK 29, target SDK 35
- Kotlin, Jetpack Compose, Material 3
- MVVM + Clean Architecture, Hilt, Room, DataStore, WorkManager, Navigation Compose

## Status

**Phase 3: core call blocking engine.** HCC CALLGUARD is an Android call screening service.
Strict mode blocks identifiable callers that are not saved in Contacts and not trusted;
blacklisted numbers are blocked in every mode. If Contacts access is missing, Strict
protection pauses instead of blocking everyone. A setup wizard requests Contacts access and
the call screening role. All 14 screens exist, with bottom navigation, Dark / Light / System
themes and a selectable accent color. Dangerous permission requested: READ_CONTACTS.

Hidden or invalid numbers are always allowed for now. Smart mode has no rules to apply
until whitelist and blacklist management is built (Phase 4); the trusted and blocked number
tables exist but are empty. Firewall, automation, analytics and backup screens show empty
states until their phases are built.

No internet permission is declared. Library components (for example WorkManager) add a
few standard permissions; the Privacy & Security screen lists the real declared set.

## Structure

```
app/src/main/java/in/hariom/callguard/
  core/         DI modules
  data/         repository implementations (DataStore)
  domain/       models, policies, repository interfaces
  database/     Room database, entities, DAOs
  navigation/   routes, bottom destinations, NavHost
  ui/           theme and shared components
  features/     one package per screen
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

No analytics and no contact or call data leaves the device.
No signing keys are stored in this repository.
