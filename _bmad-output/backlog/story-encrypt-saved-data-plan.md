---
title: "Encrypt the app's saved data on the device"
type: feature
ticket: '2'
created: '2026-12-22'
status: built
baseline_revision: 'd1efe9c13af2b65bcd5cda8486866f1e3734cac7'
route: full
route_source: pinned
risk: high
review: thorough
review_source: pinned
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
context: ['.specify/memory/constitution.md', 'openspec/changes/encrypt-saved-data/design.md', '_bmad-output/backlog/story-encrypt-saved-data.md']
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** REQ-01 … REQ-13 (story-encrypt-saved-data.md)

**Problem:** The saved data file (mood history, journal, imported Daylio data) is plain JSON on disk.

**Approach:** Seal it the same way as Basic Bodice's native app — random master key, AES-256-GCM, key wrapped by a Secure Enclave P-256 key agreement + HKDF-SHA256 — with an optional "Lock with Face ID" switch.

## Boundaries & Constraints

**Always:** Constitution III. A cancelled or failed Face ID never moves, deletes, or rewrites the saved file. Keys never leave the device (Keychain ThisDeviceOnly). The export stays plain JSON.

**Never:** No third-party packages. No passphrase way in (Bodice native has none). No iCloud sync of keys.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| REQ-01 | save | AppData with journal text | file is a v1 record; text absent | — |
| REQ-03 | wrong device | wrap opened with another device key | fails | damaged |
| REQ-06/09 | rewrap | K rewrapped to key B | opens with B, not A | — |
| REQ-08 | cancelled unlock | device key throws | stays locked | file untouched |
| REQ-10 | legacy | plain AppData JSON | loads; next save sealed | — |
| REQ-11 | tamper | one byte flipped in data | moved aside, fresh | recovery |

</frozen-after-approval>

## Code Map

- `Packages/RenewedMindKit/Sources/RenewedMindKit/Store/DataStore.swift` -- add optional `cipher: DataCipher?` (`seal(Data) throws -> Data`, `open(Data) throws -> Data`); load: if file is a v1 record → open, else decode legacy AppData; save seals when a cipher is set. Keep `LoadOutcome` and the move-aside path for damage. Add a distinct thrown/returned outcome for "key unavailable" (cancelled Face ID) that does NOT move the file: e.g. `DataCipherError.unavailable` → `LoadOutcome.locked`.
- New `.../Store/DataVault.swift` (`#if canImport(CryptoKit)`): record format and HKDF info strings from the design; `protocol DeviceKeyAgreement { var publicKey: P256.KeyAgreement.PublicKey { get }; func sharedSecret(with: P256.KeyAgreement.PublicKey) throws -> SharedSecret }`; `WrappedKey` Codable `{v, epk, iv, wrapped, lock}`; `wrap(K, for:)`, `unwrap(_:with:)`, `VaultCipher: DataCipher` holding K. Mirror basic_bodice `ios/BodiceKit/Sources/NotesKit/Vault.swift` `open` (WebCrypto ciphertext||tag) and HKDF salt of 32 zero bytes.
- Tests: Linux store tests with a fake cipher; `DataVaultTests` `#if canImport(CryptoKit)` with software `P256.KeyAgreement.PrivateKey` (run on macOS CI `swift test`).
- `RenewedMind/Services/KeychainStore.swift` -- pattern for Keychain items.
- New `RenewedMind/Services/DataKeyStore.swift` -- enclave keys (`SecureEnclave.isAvailable` else software, as basic_bodice `ios/BodiceBlock/DeviceKey.swift`), `.privateKeyUsage` and `.privateKeyUsage + .biometryCurrentSet`; Keychain service `com.renewedmind.app.datakey`, accessible AfterFirstUnlockThisDeviceOnly; LAContext reason for Face ID; enable/disable lock = rewrap.
- `RenewedMind/App/RenewedMindApp.swift` -- store set-up lines 11–32; add lock gate (lock screen view until unlocked, then load). UI-test flags `-resetData` must also reset keys.
- `RenewedMind/Views/Settings/SettingsView.swift` -- "Lock with Face ID" toggle (`settings.faceIDLock`) with REQ-13 warning; privacy text mentions encryption.
- `RenewedMindUITests/RenewedMindUITests.swift` -- assert the toggle exists; existing tests still pass (they relaunch with saved data).
- Do not change: AppData fields, export, delete-all semantics (delete-all also deletes the data key wrap).

## Tasks & Acceptance

**Execution:**
- [x] Kit: DataCipher + DataStore changes + DataVault + tests.
- [x] App: DataKeyStore, launch gate + lock screen, Settings toggle, privacy text.
- [x] UI test, README, CHANGELOG.

**Acceptance Criteria:** story REQ-01..13.

## Implementation Notes

- Kit: `DataCipher`, `DataCipherError {unavailable, damaged}`, `SealedRecord` and `LoadOutcome.locked` in `DataStore.swift`; a store that loads `.locked` refuses to save, so the file is never overwritten. `DataVault.swift` (CryptoKit only) holds the Bodice layout, `WrappedKey`, `wrap`/`unwrap` (device-key errors map to `.unavailable`, AES failures to `.damaged`) and `VaultCipher`.
- App: `DataKeyStore` reads Keychain status precisely (only `errSecItemNotFound` counts as missing; other failures are `.unavailable`). A wrap that does not open (`.damaged`) gets a new key, so the store then moves the old file aside (REQ-11). `LaunchGate` in `RenewedMindApp.swift` builds `AppModel` only after the key opens; `LockView` otherwise. Delete-all resets the keys and installs a new data key at once. `NSFaceIDUsageDescription` added to `project.yml` and `Info.plist`.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `swift test` in `Packages/RenewedMindKit` -- all pass (CryptoKit tests compile out on Linux; run in macOS CI)
- `npx -y @fission-ai/openspec@2.4.1 validate --all --strict`

**Environment:** Swift on Linux: `export PATH=/opt/swift-dl/swift-6.4.3-RELEASE-ubuntu24.04/usr/bin:$PATH`. No Xcode here: CryptoKit, Secure Enclave and app code compile only in CI; write them carefully. Reference scheme (read-only clone): `/home/user/rvmendillo/basic_bodice/ios/BodiceBlock/DeviceKey.swift`, `/home/user/rvmendillo/basic_bodice/ios/BodiceKit/Sources/NotesKit/Vault.swift`. Daylio import work is already committed; do not undo it.

### Review pass 1 (bmad-code-review, thorough; 4 lenses)

Verdicts: high 4, medium 6, low 2, false 1, deferred 3.

| Verdict | Finding | Route / evidence |
|---|---|---|
| high | Unescaped quotes in privacy text break the build | patch |
| high | deleteAllData `try?` can leave saves plain | patch |
| high | Non-atomic Keychain write can drop the wrap | patch |
| high | Face ID key invalidated leaves app locked forever | patch: Start over on lock screen |
| medium | Double load loses the move-aside outcome | patch |
| medium | Transient Keychain failure misread as missing | patch |
| medium | `cipher` setter re-enables overwriting a locked file; load without lock | patch |
| medium | Record v≠1 treated as corrupt | patch |
| medium | Lock toggle available without biometrics | patch |
| medium | REQ-13 warning untested | patch: UI test |
| low | Weak assertion in testUnavailableKeyKeepsFile | patch |
| low | Silent flip-back on toggle failure | patch |
| false | Tests cite REQ IDs missing from the OpenSpec spec | IDs are the story's (REQ-01..13); the spec uses requirement names |
| defer | Re-lock on resume; DataKeyStore unit tests; old plaintext backups | deferred-work.md |
