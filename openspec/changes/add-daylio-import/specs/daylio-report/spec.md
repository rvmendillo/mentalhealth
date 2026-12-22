# Spec Delta

## Purpose
Show a Daylio-style analysis of the person's imported Daylio history inside the app, including mood stability.

## ADDED Requirements

### Requirement: Entry point
WHILE imported Daylio entries exist, Insights SHALL show a link to the Daylio report.

#### Scenario: After import
- **WHEN** Daylio entries exist
- **THEN** Insights shows "Daylio report"

### Requirement: Overview
The report SHALL show the entry count, days logged, date range, average mood, the longest run of logged days, and Daylio's own longest chain when the backup records it.

#### Scenario: Known entries
- **WHEN** entries fall on 3 consecutive days with moods 5, 4, 3
- **THEN** the overview shows 3 days, average 4.0, longest run 3

### Requirement: Mood chart and count
The report SHALL chart the average mood for each month and show how many entries fall on each mood.

#### Scenario: Two months
- **WHEN** January averages 4 and February averages 2
- **THEN** the chart shows 4 for January and 2 for February

### Requirement: Year in Pixels
The report SHALL show one cell per day for each year, colored by that day's average mood, empty when nothing was logged.

#### Scenario: One logged day
- **WHEN** only 5 March has an entry
- **THEN** that year shows one colored cell and the rest empty

### Requirement: Mood stability
The report SHALL show a 0–100 stability score from the mean squared successive difference of daily mood averages, overall and for each month with at least four logged days, and SHALL state that Daylio's own formula is not public.

#### Scenario: Steady mood
- **WHEN** every day has mood 4
- **THEN** stability is 100

#### Scenario: Short month
- **WHEN** a month has 3 logged days
- **THEN** that month has no stability score

### Requirement: Patterns
The report SHALL show average mood for each weekday and for morning (05–11), afternoon (12–16), evening (17–21), and night (22–04).

#### Scenario: Weekday
- **WHEN** all Monday entries have mood 2
- **THEN** Monday's average is 2.0

### Requirement: Activities
The report SHALL list activities used at least three times with the average mood with and without each.

#### Scenario: Rare activity
- **WHEN** an activity appears twice
- **THEN** it is not listed

### Requirement: Goals and achievements
WHEN the backup holds goals or achievements, the report SHALL show goal check-ins, successful weeks, and unlocked achievements.

#### Scenario: Goal data
- **WHEN** the backup has 517 goal check-ins
- **THEN** the report shows 517 goal check-ins
