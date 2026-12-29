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

**Phase 4: protection rules.** Whitelist and blacklist management (add manually or from
Contacts, edit, delete, search, sort, duplicate detection), emergency numbers that are
always allowed, Smart mode rule toggles and list priority, and saved protection profiles.
**Phase 5: advanced firewall.** Prefix, country calling code, international, custom
pattern, repeated-caller and hidden caller ID rules, each with its own switch and priority,
a "test a number" tool and a preview against your saved contacts. Number parsing uses
libphonenumber. A firewall rule never blocks a saved contact, whitelisted or emergency
number. A country calling code comes from the number's prefix and does not prove where the
caller really is. Hidden-ID rules only work if the carrier reports the caller ID type.
**Phase 6: blocked call history.** Every call HCC CALLGUARD blocks is recorded on the device
with the time, number (or "Hidden number"), reason, active mode, the rule that decided and,
for a blacklisted saved contact, the contact's name. Search, date and reason filters, a
per-number filter, newest/oldest sorting, delete one or all, add a number to the whitelist
or blacklist, unblock, and CSV export through Android's file picker. Allowed calls are never
recorded, no call log permission is used, and SIM information is not recorded because
Android does not expose it reliably to a screening app without an extra permission.
**WhatsApp (optional, off by default).** With Notification access turned on by you, HCC
CALLGUARD can hide message notifications from unknown WhatsApp senders and try to press
WhatsApp's own Decline button on their calls, using the same rules as phone calls. It cannot
block WhatsApp messages or calls, because they do not pass through Android's call screening.
It only looks at WhatsApp notifications, reads the sender and type, never the message text,
and stores nothing but counters.
**Phase 7: automation.** Schedules (selected weekdays, start and end time, Strict or Smart,
optionally a saved profile), one-tap temporary protection, and temporary trusted numbers that
expire. A schedule switches protection ON when its window starts and puts back what you had
when it ends. If you change protection yourself during a window, that choice is respected
until the window ends. Schedules use WorkManager, are restored after a restart, a time zone
or clock change and an update, and are also re-checked at every incoming call, because Android
may delay background work (battery saver, Doze).
**Phase 8: analytics.** The Analytics tab and the Dashboard preview are calculated from the
blocked calls stored on the device: today, last 7 days, last 30 days and all-time totals, a
daily, weekly or monthly chart, the share of each blocking reason, Strict versus Smart, and
the most frequently blocked numbers, with a date filter. Nothing is estimated; with no data a
section says so. Allowed calls and WhatsApp notifications are not counted.
**Phase 9: backup and restore.** Export your whitelist, blacklist, firewall rules, schedules
and profiles (and optionally the protection mode and Smart rules) to a JSON file, and export
the blocked call history as CSV. Import shows a preview first: what is new, what is a
duplicate, and a report of any invalid entries. You choose Merge (adds only what is new) or
Replace (clears the current lists first), and nothing changes until you confirm. Files go
through Android's file picker, so no storage permission is needed. Backups are plain text
and not encrypted, and they contain no keys or passwords.
**Phase 10: privacy and app security.** An optional app lock with a PIN (and fingerprint or
face unlock if your phone has it), configurable auto-lock, a screen-privacy switch that hides
the app in recent apps and blocks screenshots, a permission status dashboard, export of all
your data, and controls to delete the call history or everything. The PIN is never stored: only
a salted, slow hash that is also bound to a key in the Android Keystore, with growing delays
after wrong tries. The app lock protects opening this app; call blocking keeps working while it
is locked. The database is not encrypted; it is protected by Android's app sandbox.

Internet access is used only when you tap **Check for updates** in Settings. It is never
used to screen calls and no personal data is sent. Library components (for example
WorkManager) add a few standard permissions; the Privacy & Security screen lists the real
declared set.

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

No analytics and no contact or call data leaves the device.
No signing keys are stored in this repository.
