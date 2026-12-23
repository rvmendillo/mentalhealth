# Changelog


## Unreleased

- Your own Daylio backup ships inside the app, sealed with a passphrase (AES-256-GCM, PBKDF2-SHA256 600,000 iterations), the way Basic Bodice seals its class notes. Insights › "Load my Daylio history" opens it once with the passphrase.
- Fixed: Settings › Import from Daylio now shows its result (it was hidden behind the Settings sheet).
## Unreleased

### Added
- Saved data is encrypted on the device (AES-256-GCM, data key wrapped by a Secure Enclave key, Keychain this device only), as in Basic Bodice's native app. Earlier plain files are encrypted on the next save; the export stays plain JSON.
- Optional "Lock with Face ID" in Settings: the app shows a lock screen until Face ID opens the data key. A cancelled Face ID leaves the saved file untouched.
- Import a Daylio backup (iOS or Android) in Settings › Import from Daylio. The file is read on the device only; re-importing adds no duplicates. Imported entries feed the Insights mood chart, stability, and streaks.
- Daylio report in Insights: overview, mood by month, mood count, Year in Pixels, mood stability (MSSD) overall and by month, weekday and time-of-day patterns, activities, goals, and achievements.
- Check-ins can carry activity names and an external id; saved data from earlier versions still loads.
