# Design

## Context

Kit code runs and is tested on Linux (`swift test`); the app is SwiftUI with Swift Charts, iOS 17 minimum. Foundation has no zip API on either platform. Existing engines: daily averages, streaks, and an MSSD mood-stability measure (14-day window, at least 4 days).

## Goals / Non-Goals

**Goals:** pure, testable kit functions for parsing and every report section; one import path for the app and the UI tests.

**Non-Goals:** exporting back to Daylio; importing photos, notes formatting, or HealthKit data; matching Daylio's private stability number.

## Decisions

- **Own zip reader with inflate.** A small central-directory reader plus RFC 1951 inflate (stored, fixed, dynamic blocks) in pure Swift. Alternatives: Compression framework (Apple-only, no Linux tests); a package dependency (adds supply chain; constitution V). CRC-32 is checked.
- **Mood mapping through `customMoods.mood_group_id`.** Daylio stores per-entry mood ids that point to moods; groups 1–5 are fixed best to worst. Fallback when a mood id is unknown: treat the id itself as a group if 1–5, else skip the entry and count it as skipped.
- **Stable ids.** Each imported check-in gets `externalID = "daylio-<datetime ms>-<mood id>"`; merge skips ids already stored.
- **Local time from fields.** Use the entry's `year/month/day/hour/minute` in the device calendar, not `datetime`, so days match what the person saw in Daylio.
- **Stability score.** Reuse MSSD on daily averages over the whole range and per month, mapped to 0–100 the same way as the existing measure, so Insights and the report agree.
- **Summary stored.** Goal check-ins, success weeks, achievement count, and Daylio's longest chain are stored in an optional `daylio` field on app data, decoded leniently.
- **Sample backup.** A synthetic backup built in code drives tests and the `-importSampleDaylio` UI-test argument, so no personal data enters the repo.

## Risks / Trade-offs

- [Daylio changes its format] → tolerant decoding; unknown keys ignored; missing `dayEntries` is an error.
- [Large backups] → About 1,600 entries decode in well under a second; inflate is linear.
- [Zip bombs] → cap the inflated size at 64 MB.
- [Zip64 or encrypted backups] → reported as unreadable.
