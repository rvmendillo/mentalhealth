# Tasks

## 1. Kit: reading backups

- [ ] 1.1 Zip reader with inflate and CRC-32; verified by unit tests on stored, fixed and dynamic deflate data and on corrupt input
- [ ] 1.2 Daylio parser and mood mapping; verified by unit tests on iOS-style, Android-style and plain JSON samples
- [ ] 1.3 `CheckIn` tags and external id, `AppData.daylio`; verified by decoding old saved data in a unit test
- [ ] 1.4 Merge without duplicates; verified by a unit test importing twice

## 2. Kit: report

- [ ] 2.1 Report engine: overview, monthly chart, mood count, Year in Pixels, stability overall and by month, weekday, time of day, activities, goals; verified by unit tests with hand-computed values
- [ ] 2.2 Opt-in real-backup test reading `DAYLIO_BACKUP`; verified locally against the person's file (not committed)

## 3. App

- [ ] 3.1 Settings "Import from Daylio" with document picker and result alert; verified by UI test
- [ ] 3.2 Daylio report screen and Insights link; verified by UI test with screenshots
- [ ] 3.3 `-importSampleDaylio` launch argument for UI tests

## 4. Docs and gate

- [ ] 4.1 README section and CHANGELOG entry
- [ ] 4.2 Test gate: `swift test`, `python3 Tools/validate_content.py`, OpenSpec strict validate, `bmad-code-review`, and green CI on iOS 26 and iOS 18

## Workflow follow-up

- Archive with `openspec-archive-change` after shipping.
