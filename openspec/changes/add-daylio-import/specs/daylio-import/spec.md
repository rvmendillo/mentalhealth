# Spec Delta

## Purpose
Bring a person's Daylio mood history into Renewed Mind on their device, so their insights include it.

## ADDED Requirements

### Requirement: Read Daylio backups
The app SHALL read Daylio backup files from iOS and Android: a zip archive holding `backup.daylio` as base64-encoded JSON, or that JSON on its own.

#### Scenario: iOS backup
- **WHEN** the person picks a Daylio iOS backup
- **THEN** every day entry in it is read

#### Scenario: Android backup
- **WHEN** the person picks a Daylio Android backup
- **THEN** every day entry in it is read

### Requirement: Map moods by mood group
The importer SHALL map Daylio mood group 1 to mood 5, group 2 to 4, group 3 to 3, group 4 to 2, and group 5 to 1, including custom moods.

#### Scenario: Custom mood in the top group
- **WHEN** an entry uses a custom mood named "calm" in mood group 1
- **THEN** the imported check-in has mood 5

### Requirement: Keep time and activities
The importer SHALL keep each entry's date and time and the names of its activities.

#### Scenario: Entry with activities
- **WHEN** an entry at 09:12 has activities "walk" and "family"
- **THEN** the check-in is dated at 09:12 and lists "walk" and "family"

### Requirement: No duplicates
Importing the same backup again SHALL add no entry a second time.

#### Scenario: Re-import
- **WHEN** the person imports the same backup twice
- **THEN** the second import reports 0 new entries

### Requirement: Clear failure
IF the file is not a readable Daylio backup, THEN the app SHALL show an error and leave saved data unchanged.

#### Scenario: Wrong file
- **WHEN** the person picks a file that is not a Daylio backup
- **THEN** an error is shown and no data changes

### Requirement: Stays on device
The importer SHALL send no backup content off the device.

#### Scenario: Offline import
- **WHEN** the device has no network
- **THEN** the import still succeeds

### Requirement: Feeds insights
Imported entries SHALL count in the Insights mood chart, mood stability, and streaks.

#### Scenario: After import
- **WHEN** an import adds entries
- **THEN** Insights uses them in its mood chart and stability
