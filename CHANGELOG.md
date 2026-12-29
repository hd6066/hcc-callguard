# Changelog

All notable changes are documented here. Format based on Keep a Changelog.

## [0.13.0] - Phase 10

### Added
- Optional app lock with a 4 to 8 digit PIN. The PIN is stored only as a salted PBKDF2 hash
  that is also bound to a non-exportable Android Keystore key. Weak PINs (repeated digits,
  straight runs) are refused, and wrong tries cause growing delays (30 seconds up to 15 minutes).
- Fingerprint or face unlock through Android's BiometricPrompt (strong biometrics only), with
  the PIN as fallback.
- Auto-lock after leaving the app: immediately, 30 seconds, 1, 5 or 15 minutes.
- Screen privacy switch: hides the app in recent apps and blocks screenshots.
- Permission status dashboard with shortcuts to the right Android setting.
- Your data: counts of what is stored, export of all personal data to a file, delete the call
  history, or delete everything (typed confirmation).
- USE_BIOMETRIC permission (normal, no prompt).
- Unit tests for the PIN rules, hashing, lockout, auto-lock and PIN manager.

### Notes
- The lock protects the app screens. Call blocking continues while the app is locked.
- The Room database is not encrypted. If the PIN cannot be verified (for example the Keystore key
  is lost), the only recovery is clearing the app's data in Android settings.

## [0.12.0] - Phase 9

### Added
- Backup and Restore screen: export a JSON backup of the whitelist, blacklist, firewall
  rules, schedules, profiles and, optionally, the protection mode and Smart rules.
- Export of the blocked call history as CSV from the same screen.
- Import with validation: bad files are refused with a clear message, and invalid entries
  are skipped and listed in an error report that can be copied.
- Restore preview with counts of new entries and duplicates before anything is changed.
- Merge (adds new entries, keeps yours) or Replace (clears the five lists first); both need
  an explicit confirmation. Settings are restored only if you tick the box.
- Duplicate detection: phone numbers by the same careful matching as calls, rules by type and
  value, schedules by days, times and mode, profiles by name.
- Files are written and read through Android's file picker; no storage permission.
- Unit tests for the file format, validation, round trips and the restore planning.

### Notes
- Backups are not encrypted and the blocked call history is not part of the JSON file.
- Temporary protection, temporary trusted numbers and counters are never backed up.

## [0.11.0] - Phase 8

### Added
- Analytics tab built from real data: totals for today, 7 days, 30 days and all time.
- Daily (14 days), weekly (8 weeks) and monthly (6 months) bar chart, bucketed in your
  own time zone.
- Blocking reasons with counts and shares, Strict versus Smart, hidden numbers, and the five
  most frequently blocked numbers, filtered by All time, Today, 7 days or 30 days.
- Dashboard Statistics preview shows the last 7 days instead of a placeholder.
- Aggregation done in SQL (GROUP BY) on indexed columns; no schema change.
- Unit tests for the bucketing, time zone handling and percentages.

### Notes
- Only calls blocked on this device are counted. Nothing is estimated or filled in.

## [0.10.0] - Phase 7

### Added
- Automation screen: schedules with weekdays, start and end time (also overnight), Strict or
  Smart mode or a saved profile; create, edit, delete, enable or disable, next start shown.
- Temporary protection for 30 minutes to 8 hours, in Strict or Smart mode.
- Temporary trusted numbers that expire after 1 hour, 4 hours, 24 hours or 7 days.
- A schedule turns protection ON for its window and restores the previous state afterwards.
  A manual change during the window is detected and never overridden.
- WorkManager scheduling, with recovery after restart, time zone or clock changes, app update
  and delayed work (the state is also checked at every incoming call and when the app opens).
- Dashboard banner while automation is active.
- RECEIVE_BOOT_COMPLETED permission (normal, no prompt) for restoring schedules.
- Room schema v6 with real migration. Unit tests for the schedule calculator and the
  automation rules (manual override, restore, profiles, temporary protection).

### Notes
- Android may delay WorkManager by minutes or more; exact alarms are not used because they
  need a special permission. Calls are always screened with the state the schedules require.

## [0.9.0] - WhatsApp management

### Added
- Optional WhatsApp screen (Protection, WhatsApp). Off by default.
- Hides message notifications from unknown senders and tries to press WhatsApp's Decline
  button on calls from unknown senders, using the same engine as phone calls (mode, whitelist,
  blacklist, emergency numbers, firewall rules, saved contacts).
- Only WhatsApp and WhatsApp Business notifications are looked at. Group chats, group
  summaries, ongoing calls and every other app are ignored. Message text is never read.
- Editable Decline button words, because WhatsApp's wording depends on language and version.
- Counters and a last-event line for checking that it works; no sender data is stored.
- Notification access status with steps for Android's restricted-settings block.
- Unit tests for the notification classifier, sender detection and Decline button lookup.

### Notes
- Messages cannot be blocked and calls cannot be rejected through Android; this only hides
  notifications and presses a button WhatsApp provides, which can stop working after a
  WhatsApp update. Senders shown as a saved name are treated as known and left alone.

## [0.8.0] - Phase 6

### Added
- Blocked call history with search, date filters (today, 7 days, 30 days), reason filters,
  a per-number filter and newest/oldest sorting.
- Delete one record, clear the whole history (with confirmation).
- Add a blocked number to the whitelist or blacklist, or unblock it (removes it from the
  blacklist and adds it to the whitelist), each after an explicit action.
- CSV export of the filtered history through Android's file picker (no storage permission).
  Free-text fields are protected against spreadsheet formula injection.
- Each record stores the rule identifier and, for blacklisted saved contacts, the contact name.
- Room schema v5 with real migration and indexes on reason and number.
- Unit tests for the CSV export, date ranges and rule identifiers.

### Notes
- Only blocked calls are recorded. SIM information is not recorded (not reliably available
  without READ_PHONE_STATE, which is not requested).

## [0.7.0] - Phase 5

### Added
- Firewall rules: prefix, country calling code, international, custom pattern
  (digits, X wildcard, trailing *), repeated caller, private caller ID, unavailable caller ID.
- Per-rule enable switch, priority (move up or down), edit and delete.
- "Test a number" tool and a preview that counts how many saved contacts a rule matches.
- libphonenumber for international number parsing; home country taken from the SIM or locale.
- Rules never block saved contacts, whitelisted or emergency numbers. Without Contacts
  access, number rules cannot run (calls are allowed) and the Firewall screen says so.
- Repeated-caller counts live in memory only and only while such a rule is enabled.
- Room schema v4 (firewall_rules) with a real migration.
- Unit tests for every rule type, the validator, the tracker and the engine integration.

### Notes
- Strict mode only uses the caller-ID rules; it already blocks every unsaved number.
- Country codes come from the number prefix and do not prove where a caller is.

## [0.6.0] - Phase 4

### Added
- Whitelist and blacklist screens: add manually, pick from Contacts (no extra permission),
  edit, delete, search, sort and duplicate detection.
- Add a blocked caller to the whitelist or blacklist straight from Blocked History.
- Emergency numbers: whitelist entries that are allowed even when blacklisted.
- Smart mode rules with individual toggles (blacklist, whitelist, block callers not in
  contacts) and a choice of which list wins when a number is on both.
- Protection profiles: save the current mode and rules under a name, apply or delete later.
- Blocked calls now record which rule caused the decision.
- Room schema v3 (profiles table, emergency flag, rule label) with a real migration.
- Unit tests for the engine priorities and the list search and sort.

### Notes
- Strict mode always applies emergency numbers, the blacklist, the whitelist and Contacts.
- Hidden numbers are still always allowed; firewall rules come in Phase 5.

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

### Added
- Real call screening: `HccCallScreeningService` decides locally with `CallDecisionEngine`.
- Strict mode: allows saved contacts and trusted numbers, blocks other identifiable numbers.
- Blacklisted numbers are blocked even when saved. Protection OFF allows every call.
- Missing Contacts permission pauses Strict protection (calls are allowed) and shows an
  in-app notice plus an optional notification.
- Hidden, restricted and invalid numbers are allowed safely.
- `PhoneNumberNormalizer` with careful matching (no loose suffix matching between two
  national-format numbers).
- Duplicate-callback protection, a 3 second decision timeout and fail-open error handling.
- Room schema v2 (trusted_numbers, blocked_numbers, blocked_calls) with a real migration.
- Dashboard counters, recent blocked calls and a basic blocked-call list are now real.
- Unit tests for the normalizer, the decision engine, the duplicate guard and the pause rule.

### Notes
- Blocked calls are rejected without ringing. Android may still add them to the system call log.
- Trusted and blocked number tables are empty until Phase 4 adds management screens.

## [0.3.0] - Phase 2

### Added
- Setup wizard (6 steps): welcome, how call screening works, Contacts permission,
  call screening role, readiness check, enable protection.
- READ_CONTACTS runtime permission flow with granted / not asked / denied / blocked states
  and a shortcut to Android app settings when Android will not ask again.
- Call screening role request through RoleManager, with detection of role loss on resume.
- Protection readiness indicator on the Dashboard and Protection screens.
- Declared `HccCallScreeningService` (BIND_SCREENING_SERVICE) so Android can offer the role.
- Unit tests for permission status and readiness logic.

### Notes
- The service allows every call in this phase. Call blocking arrives in Phase 3.
- READ_CALL_LOG is not requested.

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
