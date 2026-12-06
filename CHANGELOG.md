# Changelog

All notable changes are documented here. Format based on Keep a Changelog.

## [0.2.0] - Phase 1

### Added
- 14 screens: Splash, Onboarding, Dashboard, Protection, Blocked History, Whitelist,
  Blacklist, Firewall, Automation, Analytics, Backup & Restore, Privacy & Security,
  Settings, About.
- Bottom navigation with state preservation and proper back navigation.
- Animated protection switch, Strict mode confirmation dialog.
- Accent color selection (Blue, Purple, Teal) and persisted theme.
- Persisted onboarding, protection switch and protection mode preferences.
- Privacy screen that reads the app's real declared permissions.
- Unit tests for accent, protection mode and Strict-mode warning policy.

### Changed
- Phase 0 placeholder home screen replaced by the real dashboard.

### Not included
- Call blocking, permissions and call screening (later phases).

## [0.1.0] - Phase 0

### Added
- Android project foundation (Kotlin, Compose, Material 3, Gradle Kotlin DSL, min SDK 29).
- Hilt, Room (schema v1), DataStore, WorkManager and Navigation Compose foundations.
- Dark / Light / System theme foundation with a persisted selection.
- R8/ProGuard baseline rules (R8 disabled until Phase 14).
- GitHub Actions debug APK workflow.
