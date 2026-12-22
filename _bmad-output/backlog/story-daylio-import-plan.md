---
title: 'Import a Daylio backup and see a Daylio-style report'
type: feature
ticket: '1'
created: '2026-12-22'
status: in-progress
baseline_revision: 'd56cda13965447b342bdeb02050a716fb29f9e55'
route: full
route_source: pinned
risk: medium
review: ''
review_source: ''
lenses_ran: []
review_loop_iteration: 0
context: ['.specify/memory/constitution.md', 'docs/process.md', 'openspec/changes/add-daylio-import/design.md']
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** REQ-01 … REQ-27 (story-daylio-import.md)

**Problem:** A person's years of Daylio mood history cannot enter Renewed Mind, so its insights start empty and there is no Daylio-style analysis of that history.

**Approach:** Read the backup on the device in the kit (zip + inflate + JSON), merge entries into check-ins without duplicates, and add a report engine plus a SwiftUI report screen reached from Insights.

## Boundaries & Constraints

**Always:** Constitution III — backup content never leaves the device. Old saved data still decodes. Moods map by mood group (1→5 … 5→1).

**Never:** No third-party packages. No export to Daylio. No photos, notes formatting, or HealthKit import. Never commit the person's backup.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| REQ-02 | iOS backup | zip with base64 JSON | all entries read | — |
| REQ-03 | Android backup | zip with plain or base64 JSON | all entries read | — |
| REQ-05 | custom mood | "calm" in group 1 | mood 5 | unknown mood id skipped and counted |
| REQ-08 | re-import | same file twice | second adds 0 | — |
| REQ-10 | bad file | random bytes, truncated zip, JSON without dayEntries, bad CRC | error message | data unchanged |
| REQ-21 | short month | 3 logged days | no month score | — |
| REQ-25 | rare activity | used twice | not listed | — |

</frozen-after-approval>

## Code Map

- `Packages/RenewedMindKit/Sources/RenewedMindKit/Models/UserModels.swift` -- `CheckIn` (synthesized Codable; optional fields decode leniently), `AppData` (manual tolerant decode; add `daylio` key).
- `.../Engine/MoodAnalytics.swift` -- `dailyAverages`, `streak`; reuse.
- `.../Engine/EnergyModel.swift:153` -- `MoodStability` MSSD→score formula `(1 - mssd/4)*100`; reuse the same mapping.
- `RenewedMind/App/AppModel.swift` -- `data`, `persist()`, `alertMessage`; add import.
- `RenewedMind/App/RenewedMindApp.swift:31` -- launch args; add `-importSampleDaylio`.
- `RenewedMind/Views/Settings/SettingsView.swift` -- add import section.
- `RenewedMind/Views/Insights/InsightsView.swift` -- add report link card.
- `RenewedMindUITests/RenewedMindUITests.swift` -- add UI test.
- Do not change: existing Insights cards, `MoodStability.compute` behavior.

## Tasks & Acceptance

**Execution:**
- [ ] `.../Import/ZipReader.swift` -- central directory, stored + deflate inflate, CRC-32, 64 MB cap -- no zip API on Linux.
- [ ] `.../Import/DaylioBackup.swift` -- parse, map, `checkIns(calendar:)`, `summary`, `merge` -- REQ-02..08, 10.
- [ ] `.../Import/DaylioSample.swift` -- synthetic backup builder -- tests and UI tests.
- [ ] `.../Models/UserModels.swift` -- `CheckIn.tags`, `CheckIn.externalID`, `AppData.daylio`.
- [ ] `.../Engine/DaylioReport.swift` -- every report section -- REQ-14..27.
- [ ] `Packages/RenewedMindKit/Tests/RenewedMindKitTests/DaylioTests.swift` -- matrix rows + report values + opt-in real backup.
- [ ] App: AppModel import, Settings, Insights link, `DaylioReportView.swift`, launch arg -- REQ-01, 09, 12, 13.
- [ ] UI test + README + CHANGELOG.

**Acceptance Criteria:** as story REQ-01..27.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

See openspec design.md. Local day comes from entry fields `year/month/day/hour/minute` (Daylio month is 0-based on Android; verify against `datetime`).

## Verification

**Commands:**
- `swift test` in `Packages/RenewedMindKit` -- all pass
- `DAYLIO_BACKUP=<path> swift test --filter DaylioRealBackupTests` -- 1,647 entries, moods 741/431/283/147/45
- `python3 Tools/validate_content.py`; `npx -y @fission-ai/openspec@2.4.1 validate --all --strict`
- CI iOS 26 + iOS 18 green

**Environment:** Swift on this Linux box: `export PATH=/opt/swift-dl/swift-6.4.3-RELEASE-ubuntu24.04/usr/bin:$PATH`. The iOS app and UI tests cannot build here (no Xcode); write them carefully against existing patterns, CI builds them after push. The real backup lives at `/root/.claude/uploads/da483df8-e53c-53df-8dba-db33c495ad62/26df9cc2-ios_backup_2026_12_22.daylio` (private: never copy into the repo, never print its contents beyond counts).
