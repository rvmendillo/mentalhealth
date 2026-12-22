# Proposal

Source: BMAD story `_bmad-output/backlog/story-encrypt-saved-data.md`, from the person's choice to encrypt saved app data.

## Why

The saved data file holds mood history, journal entries and imported Daylio data. File protection guards it while the phone is locked; encryption with a Keychain key also keeps it unreadable in device backups and file copies.

## What Changes

- The data file is sealed the same way as Basic Bodice's native app: random master key, AES-256-GCM, key wrapped by a Secure Enclave key of this device.
- Settings gains an optional "Lock with Face ID" that asks for Face ID at launch, like Bodice's app lock.
- Old plain JSON files load once and are saved encrypted.
- A file that fails to decrypt is moved aside, as unreadable files are today.

## Capabilities

### New Capabilities
- `data-encryption`: how the app's saved data is protected at rest.

### Modified Capabilities

## Impact

- Kit: `DataStore` takes an optional cipher; a CryptoKit AES-GCM cipher where CryptoKit exists.
- App: Keychain key creation; store set up with the cipher.
- Constitution principles touched: III (privacy), II (tests), V (no new dependencies).
