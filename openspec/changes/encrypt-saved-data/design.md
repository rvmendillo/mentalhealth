# Design

## Context

`DataStore` writes one JSON file with iOS file protection. Kit tests run on Linux (no CryptoKit) and on macOS in CI. The person asked for the same scheme as Basic Bodice's native app (`ios/BodiceBlock/DeviceKey.swift`, `ios/BodiceKit/Sources/NotesKit/Vault.swift`).

## Decisions

- **Bodice layout.** A random 32-byte master key K. The file is `{"v":1,"iv","data"}` (base64), `data` = AES-GCM ciphertext followed by its 16-byte tag (WebCrypto layout), under `HKDF-SHA256(K, salt 32 zero bytes, info "Renewed Mind saved data v1")` with AAD `"data"`.
- **Wrapped key.** `{"v":1,"epk","iv","wrapped","lock"}`: an ephemeral P-256 key agreement with the device key; `HKDF-SHA256(shared, salt 32 zero bytes, info "Renewed Mind data key v1")` wraps K with AES-GCM. Stored in the Keychain, `AfterFirstUnlockThisDeviceOnly` (saves can happen during background audio).
- **Device keys.** Secure Enclave P-256 key agreement keys, kept as their encrypted handles in the Keychain: one with `.privateKeyUsage` (no prompt), one with `.privateKeyUsage, .biometryCurrentSet` when the lock is on. Software keys in the simulator, as Bodice does.
- **Kit/app split.** The kit holds the format and the wrap behind a `DeviceKeyAgreement` protocol, built `#if canImport(CryptoKit)`; `DataStore` takes an optional `DataCipher`. The app supplies enclave keys, LocalAuthentication and the lock screen.
- **Legacy.** A file that decodes as `AppData` (no `iv`/`data` record) is read as plain and saved encrypted next time.
- **Failure.** Damaged ciphertext or wrap: the existing move-aside path. A cancelled or failed Face ID never touches the file.

## Risks / Trade-offs

- [Face ID re-enrolled while locked] → the biometric key is invalidated; the data cannot open. Warned when turning the lock on; Export is the backup.
- [Restore to a new phone] → device-only keys do not travel; Export moves data.
