# Spec Delta

## Purpose
Keep everything the app saves unreadable outside the app on the person's device.

## ADDED Requirements

### Requirement: Encrypted at rest
The app SHALL save its data file encrypted with AES-256-GCM under a random 32-byte master key that is kept only wrapped by a Secure Enclave key of this device.

#### Scenario: Saved file
- **WHEN** the app saves a journal entry
- **THEN** the file on disk does not contain the entry's text

### Requirement: Old files migrate
The app SHALL load an unencrypted data file and save it encrypted.

#### Scenario: Upgrade
- **WHEN** the person updates from a version that saved plain JSON
- **THEN** their data loads and the next save is encrypted

### Requirement: Unreadable file
IF the data file cannot be decrypted, THEN the app SHALL move it aside and start with fresh data.

#### Scenario: Tampered file
- **WHEN** a byte of the file is changed
- **THEN** the app starts fresh and keeps the old file aside

### Requirement: Readable export
The data export SHALL stay plain JSON.

#### Scenario: Export
- **WHEN** the person exports their data
- **THEN** the exported file is readable JSON

### Requirement: Optional Face ID lock
WHERE the person turns on "Lock with Face ID", the app SHALL ask for Face ID before showing anything at launch.

#### Scenario: Locked launch
- **WHEN** the lock is on and the app opens
- **THEN** a lock screen shows until Face ID succeeds

#### Scenario: Cancelled
- **WHEN** Face ID is cancelled
- **THEN** the app stays locked and the saved file is unchanged
