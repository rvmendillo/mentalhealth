# Proposal

Source: BMAD story `_bmad-output/backlog/story-daylio-import.md` (Import a Daylio backup and see a Daylio-style report), from the person's request to see their Daylio analysis, including mood stability, inside the app.

## Why

People who kept a mood diary in Daylio lose years of history when they move to Renewed Mind. Importing that history lets the app's insights, and a Daylio-style report, work from day one.

## What Changes

- Settings gains "Import from Daylio": the person picks a `.daylio` backup (iOS or Android) and it is read on the device.
- Imported entries become check-ins with mapped moods, time, and activity names; re-imports add no duplicates.
- Insights gains a "Daylio report" with overview, mood chart, mood count, Year in Pixels, mood stability (overall and by month), weekday and time-of-day averages, activities, goals, and achievements.
- Check-ins gain two optional stored fields (activity names, source id). Old saved data still loads.

## Capabilities

### New Capabilities
- `daylio-import`: reading Daylio backups on the device and merging them into the person's check-ins.
- `daylio-report`: the Daylio-style analysis of imported entries.

### Modified Capabilities

## Impact

- Kit: new import (zip reader with inflate, Daylio parser) and report engine; `CheckIn` and `AppData` gain optional fields.
- App: Settings import button, Insights link, new report screen, a UI-testing launch argument.
- Constitution principles touched: I (story then change), II (tests with the code), III (privacy: the backup never leaves the device), V (iOS 17 minimum, no new dependencies).
