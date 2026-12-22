---
id: 2
type: story
title: "Encrypt the app's saved data on the device"
okrs: []
invariants: []
context:
  - .specify/memory/constitution.md
after: []
refined: true
hitl: false
risk: high
---

# Encrypt the app's saved data on the device

## Description

Everything the app saves (check-ins, imported Daylio history, journal, reframes, chat) is encrypted on the device, so the file is unreadable outside the app.

## Requirements

- **REQ-01 — Encrypt on save:** WHEN the app saves data, the store shall write it with AES-256-GCM under a key derived from the data key.
- **REQ-02 — Random data key:** WHEN no data key exists, the app shall create a random 32-byte data key.
- **REQ-03 — Device-bound wrap:** The app shall keep the data key only wrapped by a Secure Enclave key of this device, as Basic Bodice does.
- **REQ-04 — This device only:** The app shall store the wrapped key and the enclave key handle in the Keychain, this device only.
- **REQ-05 — Decrypt on load:** WHEN the app starts with the lock off, the store shall decrypt and load the saved data without a prompt.
- **REQ-06 — Lock switch:** WHEN the person turns on "Lock with Face ID" in Settings, the app shall rewrap the data key with a Face ID-only enclave key.
- **REQ-07 — Locked launch:** WHILE the lock is on, the app shall show a lock screen until Face ID opens the data key.
- **REQ-08 — Cancelled Face ID:** IF Face ID is cancelled or fails, THEN the app shall stay locked and keep the saved file.
- **REQ-09 — Lock off:** WHEN the person turns the lock off after Face ID, the app shall rewrap the data key with the device key.
- **REQ-10 — Migrate old files:** WHEN the saved file is unencrypted JSON, the store shall load it and save it encrypted.
- **REQ-11 — Damaged file:** IF the file or its wrapped key cannot be opened with a valid key, THEN the store shall move the file aside and start fresh.
- **REQ-12 — Export stays readable:** The "Export my data" file shall stay plain JSON the person can read.
- **REQ-13 — Warn on lock:** WHEN the person turns the lock on, the app shall say that changing Face ID makes the data unreadable without an export.

## Invariants & Boundaries

- Constitution III (privacy).
- Must not change: what is stored, the export format, delete-all.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-01, 05 | Save then load (software device key) | Same data; file has no plain text | Unit test (macOS CI) |
| REQ-03 | Wrap with one device key, open with another | Fails | Unit test |
| REQ-06, 09 | Rewrap to a second key and back | Data opens with the new key only | Unit test |
| REQ-08 | Unlock cancelled | File unchanged, still locked | Unit test with a failing key |
| REQ-10 | Plain JSON file | Loads; next save encrypted | Unit test (Linux) |
| REQ-11 | Flipped byte | Moved aside; fresh | Unit test |
| REQ-06, 07 | Simulator, software key | Lock switch visible; app opens normally with lock off | UI test |

Verify: On an iPhone, turn on "Lock with Face ID", close the app, open it: Face ID is asked before anything shows.

## Notes

- Decision (2026-12-22): The person chose "Encrypt saved app data", the same way as Basic Bodice's native app (rvmendillo/basic_bodice ios/BodiceBlock/DeviceKey.swift, NotesKit/Vault.swift): random master key, AES-256-GCM, Secure Enclave P-256 key agreement + HKDF-SHA256 wrap.
- Decision (2026-12-22): Face ID lock is optional (Settings), like Bodice's app lock; off by default.
- Decision (2026-12-22): Deleting all data keeps the key; it protects nothing without the file.
