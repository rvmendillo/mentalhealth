// The saved data's key, kept the way Basic Bodice's native app keeps its key (ios/BodiceBlock/DeviceKey.swift):
// a P-256 key agreement key in the Secure Enclave, on this iPhone only. The Keychain keeps only the enclave key's
// encrypted handle and the wrapped data key (RenewedMindKit DataVault), AfterFirstUnlockThisDeviceOnly so saves work
// during background audio. One device key needs no prompt; with "Lock with Face ID" on, the data key is wrapped
// instead for a second key that only Face ID can use. Without a Secure Enclave (the simulator) software keys are used.
import Foundation
import CryptoKit
import LocalAuthentication
import Security
import RenewedMindKit

/// A Secure Enclave key, opened with an authentication context (Face ID asks when it is used).
private struct EnclaveKey: DeviceKeyAgreement {
    let key: SecureEnclave.P256.KeyAgreement.PrivateKey
    var publicKey: P256.KeyAgreement.PublicKey { key.publicKey }
    func sharedSecret(with publicKey: P256.KeyAgreement.PublicKey) throws -> SharedSecret {
        try key.sharedSecretFromKeyAgreement(with: publicKey)
    }
}

struct DataKeyStore: Sendable {
    var service = "com.renewedmind.app.datakey"

    static let unlockReason = "Unlock your Renewed Mind journal"

    private enum Account {
        static let wrap = "wrap"
        static let device = "device"   // no prompt
        static let face = "face"       // Face ID only
        static func kind(_ account: String) -> String { account + "-kind" }
    }

    private enum Read { case found(Data), notFound, failed }

    // MARK: Keychain

    private func base(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    private func read(_ account: String) -> Read {
        var query = base(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &out)
        switch status {
        case errSecSuccess: return (out as? Data).map(Read.found) ?? .failed
        case errSecItemNotFound: return .notFound
        default: return .failed // for example before the first unlock: never treated as missing
        }
    }

    /// Updates the item in place, or adds it when missing. Never deletes first, so a failed write keeps the old item.
    private func write(_ data: Data, _ account: String) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, // never synced or backed up
        ]
        let status = SecItemUpdate(base(account) as CFDictionary, attributes as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw DataCipherError.unavailable }
        var add = base(account)
        add.merge(attributes) { _, new in new }
        guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else { throw DataCipherError.unavailable }
    }

    /// The item's data; `.notFound` → nil; any other failure → `.unavailable`.
    private func readOrNil(_ account: String) throws -> Data? {
        switch read(account) {
        case .found(let data): return data
        case .notFound: return nil
        case .failed: throw DataCipherError.unavailable
        }
    }

    private func isEnclave(_ account: String) throws -> Bool {
        try readOrNil(Account.kind(account)) == Data("enclave".utf8)
    }

    private func delete(_ account: String) { SecItemDelete(base(account) as CFDictionary) }

    /// Removes the wrapped key and both device keys.
    func reset() {
        for account in [Account.wrap, Account.device, Account.face] {
            delete(account)
            delete(Account.kind(account))
        }
    }

    // MARK: Device keys

    /// A new device key; only Face ID can use it when `faceID` is true.
    private func makeDeviceKey(_ account: String, faceID: Bool) throws -> P256.KeyAgreement.PublicKey {
        if SecureEnclave.isAvailable {
            let flags: SecAccessControlCreateFlags = faceID ? [.privateKeyUsage, .biometryCurrentSet] : [.privateKeyUsage]
            guard let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
                                                               flags, nil) else { throw DataCipherError.unavailable }
            let key = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: access)
            try write(key.dataRepresentation, account)
            try write(Data("enclave".utf8), Account.kind(account))
            return key.publicKey
        } else {
            let key = P256.KeyAgreement.PrivateKey() // the simulator
            try write(key.rawRepresentation, account)
            try write(Data("software".utf8), Account.kind(account))
            return key.publicKey
        }
    }

    /// The device key in `account`. A missing key is `.damaged`; one that cannot be read now is `.unavailable`.
    private func deviceKey(_ account: String, context: LAContext?) throws -> DeviceKeyAgreement {
        guard let blob = try readOrNil(account) else { throw DataCipherError.damaged }
        if try isEnclave(account) {
            do {
                return EnclaveKey(key: try SecureEnclave.P256.KeyAgreement.PrivateKey(
                    dataRepresentation: blob, authenticationContext: context))
            } catch { throw DataCipherError.unavailable }
        }
        guard let key = try? P256.KeyAgreement.PrivateKey(rawRepresentation: blob) else { throw DataCipherError.damaged }
        return key
    }

    // MARK: Data key

    /// True when the data key is wrapped for the Face ID-only key.
    var isLockOn: Bool {
        guard case .found(let data) = read(Account.wrap), let wrap = try? WrappedKey.decode(data) else { return false }
        return wrap.lock
    }

    /// The cipher for the saved file. With no data key yet, a random one is made and wrapped for the device key
    /// (no prompt). With the lock on, Face ID is asked. Throws `.unavailable` when Face ID is cancelled or fails
    /// or the Keychain cannot be read now; the caller must then leave the saved file alone.
    func openCipher() async throws -> VaultCipher {
        switch read(Account.wrap) {
        case .failed:
            throw DataCipherError.unavailable
        case .notFound:
            return try makeNewDataKey()
        case .found(let data):
            guard let wrap = try? WrappedKey.decode(data) else { return try makeNewDataKey() }
            let account = wrap.lock ? Account.face : Account.device
            if wrap.lock, try !isEnclave(account) {
                // A software key (the simulator) has no Face ID of its own: ask first.
                try await authenticate()
            }
            let service = self.service
            do {
                let key = try await Task.detached(priority: .userInitiated) {
                    let context = LAContext()
                    context.localizedReason = DataKeyStore.unlockReason
                    let store = DataKeyStore(service: service)
                    return try DataVault.unwrap(wrap, with: try store.deviceKey(account, context: context))
                }.value
                return VaultCipher(key: key)
            } catch DataCipherError.damaged {
                // The wrap does not open with this device's key: start with a new key. The saved file then
                // fails to open and is moved aside by the store (REQ-11).
                return try makeNewDataKey()
            }
        }
    }

    /// A new random data key, wrapped for the device key (no prompt). Any Face ID key is removed.
    func makeNewDataKey() throws -> VaultCipher {
        delete(Account.face)
        delete(Account.kind(Account.face))
        let key = DataVault.newDataKey()
        let device = try makeDeviceKey(Account.device, faceID: false)
        try write(try DataVault.wrap(key, for: device, lock: false).encoded(), Account.wrap)
        return VaultCipher(key: key)
    }

    /// Turns the Face ID lock on or off by rewrapping `key`. Face ID is asked either way; nothing changes if it
    /// is cancelled.
    func setLock(_ on: Bool, key: SymmetricKey) async throws {
        try await authenticate()
        if on {
            let face = try makeDeviceKey(Account.face, faceID: true)
            try write(try DataVault.wrap(key, for: face, lock: true).encoded(), Account.wrap)
        } else {
            let device: P256.KeyAgreement.PublicKey
            if try readOrNil(Account.device) != nil {
                device = try deviceKey(Account.device, context: nil).publicKey
            } else {
                device = try makeDeviceKey(Account.device, faceID: false)
            }
            try write(try DataVault.wrap(key, for: device, lock: false).encoded(), Account.wrap)
            delete(Account.face)
            delete(Account.kind(Account.face))
        }
    }

    /// Face ID (or the passcode when Face ID is not set up) before changing the lock.
    private func authenticate() async throws {
        let context = LAContext()
        var error: NSError?
        let policy: LAPolicy = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
            ? .deviceOwnerAuthenticationWithBiometrics : .deviceOwnerAuthentication
        do {
            guard try await context.evaluatePolicy(policy, localizedReason: Self.unlockReason) else {
                throw DataCipherError.unavailable
            }
        } catch {
            throw DataCipherError.unavailable
        }
    }

    /// "Face ID" or "Touch ID", as this device has.
    static var biometryName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return context.biometryType == .touchID ? "Touch ID" : "Face ID"
    }

    /// True when this device can use Face ID or Touch ID.
    static var canUseBiometrics: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    }
}
