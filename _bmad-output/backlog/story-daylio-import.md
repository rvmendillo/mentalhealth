---
id: 1
type: story
title: "Import a Daylio backup and see a Daylio-style report"
okrs: []
invariants: []
context:
  - .specify/memory/constitution.md
  - docs/process.md
after: []
refined: true
hitl: false
risk: medium
---

# Import a Daylio backup and see a Daylio-style report

## Description

A person who kept a mood diary in Daylio can bring that history into Renewed Mind on their device and see it analyzed the way Daylio does, including mood stability, alongside the app's own insights.

## Requirements

- **REQ-01 — Pick a backup:** WHEN the person taps "Import from Daylio" in Settings, the app shall open the system document picker.
- **REQ-02 — Read iOS backups:** WHEN the person picks a Daylio iOS backup file, the importer shall read every day entry in it.
- **REQ-03 — Read Android backups:** WHEN the person picks a Daylio Android backup file, the importer shall read every day entry in it.
- **REQ-04 — Map moods by group:** The importer shall map Daylio mood group 1 to mood 5 and mood group 5 to mood 1.
- **REQ-05 — Custom moods:** The importer shall map each custom mood through the mood group it belongs to.
- **REQ-06 — Keep time:** The importer shall keep each entry's date and time.
- **REQ-07 — Keep activities:** The importer shall keep the activity names attached to each entry.
- **REQ-08 — No duplicates:** WHEN the person imports the same backup twice, the app shall add no entry a second time.
- **REQ-09 — Report result:** WHEN an import finishes, the app shall show how many entries it added.
- **REQ-10 — Bad file:** IF the picked file is not a readable Daylio backup, THEN the app shall show an error and leave saved data unchanged.
- **REQ-11 — On device:** The importer shall send no backup content off the device.
- **REQ-12 — Feed insights:** WHEN entries are imported, the Insights mood chart, mood stability, and streaks shall include them.
- **REQ-13 — Report entry point:** WHILE Daylio entries exist, the Insights screen shall show a link to the Daylio report.
- **REQ-14 — Overview:** The Daylio report shall show the entry count, days logged, date range, and average mood.
- **REQ-15 — Longest chain:** The Daylio report shall show the longest run of logged days computed from the entries.
- **REQ-16 — Daylio's chain:** WHEN the backup records Daylio's own longest chain, the Daylio report shall show that value too.
- **REQ-17 — Mood chart:** The Daylio report shall chart the average mood for each month.
- **REQ-18 — Mood count:** The Daylio report shall show how many entries fall on each of the five moods.
- **REQ-19 — Year in Pixels:** The Daylio report shall show one colored cell per logged day for each year.
- **REQ-20 — Stability overall:** The Daylio report shall show a mood stability score from the MSSD of daily mood averages.
- **REQ-21 — Stability by month:** The Daylio report shall chart the mood stability score for each month with at least four logged days.
- **REQ-22 — Honest note:** The Daylio report shall state that Daylio's own stability formula is not public.
- **REQ-23 — Weekdays:** The Daylio report shall show the average mood for each day of the week.
- **REQ-24 — Time of day:** The Daylio report shall show the average mood for morning, afternoon, evening, and night.
- **REQ-25 — Activities:** The Daylio report shall list activities used at least three times with average mood with and without them.
- **REQ-26 — Goals:** WHEN the backup holds goals, the Daylio report shall show goal check-ins and successful weeks.
- **REQ-27 — Achievements:** WHEN the backup holds achievements, the Daylio report shall show how many are unlocked.

## Invariants & Boundaries

- Constitution III (privacy): the backup is read on the device only.
- Must not change: existing check-ins, Insights cards, and stored data written before import.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-02, REQ-04–07 | Synthetic iOS backup (zip, base64 JSON) | Entries with mapped moods, times, tags | Unit test |
| REQ-03 | Synthetic Android backup | Same entries | Unit test |
| REQ-08 | Same backup imported twice | Second import adds 0 | Unit test |
| REQ-10 | Random bytes, truncated zip, JSON without entries | Error; data unchanged | Negative unit tests |
| REQ-14–27 | Synthetic entries with known values | Each report section equals hand-computed values | Unit tests |
| REQ-01, REQ-09, REQ-12–13 | UI test imports the sample backup | Result shown; report link and sections visible | UI test |
| REQ-02 (real) | The person's backup (not committed) | 1,647 entries, 2023-10-25 to 2026-12-22, moods 5/4/3/2/1 = 741/431/283/147/45 | Opt-in unit test with `DAYLIO_BACKUP` |

Verify: Import the backup in Settings, open Insights → Daylio report, and compare the counts with the Daylio app.

## References

- constitution — .specify/memory/constitution.md, III Privacy and V Project principles
- process — docs/process.md, The flow

## Notes

- Decision (2026-12-22): The report lives inside the app, not as a hosted page. Source: the person's answer in planning.
- Decision (2026-12-22): Mood stability uses MSSD on daily averages (the app's existing measure); Daylio's formula is not public.
- Assumption: Daylio backups keep moods in `customMoods` with `mood_group_id` 1 (best) to 5 (worst), as in schema version 19.
