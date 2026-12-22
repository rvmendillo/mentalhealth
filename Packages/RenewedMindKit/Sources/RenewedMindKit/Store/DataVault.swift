// The saved file sealed the way Basic Bodice's native app seals its notes (ios/BodiceBlock/DeviceKey.swift,
// ios/BodiceKit/Sources/NotesKit/Vault.swift): a random 32-byte data key K; the file is AES-256-GCM under
// HKDF-SHA256(K, salt 32 zero bytes, info "Renewed Mind saved data v1") with additional data "data", written as
// WebCrypto does (ciphertext followed by its 16-byte tag). K is kept only wrapped: an ephemeral P-256 key agreement
// with a key of this device (Secure Enclave on an iPhone), HKDF-SHA256(shared, salt 32 zero bytes,
// info "Renewed Mind data key v1"), AES-GCM.
#if canImport(CryptoKit)
import Foundation
import CryptoKit

/// A device key that can agree a shared secret: a Secure Enclave key in the app, a software key in tests.
public protocol DeviceKeyAgreement {
    var publicKey: P256.KeyAgreement.PublicKey { get }
    func sharedSecret(with publicKey: P256.KeyAgreement.PublicKey) throws -> SharedSecret
}

extension P256.KeyAgreement.PrivateKey: DeviceKeyAgreement {
    public func sharedSecret(with publicKey: P256.KeyAgreement.PublicKey) throws -> SharedSecret {
        try sharedSecretFromKeyAgreement(with: publicKey)
    }
}

/// The data key wrapped for one device key, kept in the Keychain (this device only).
public struct WrappedKey: Codable, Equatable, Sendable {
    public let v: Int
    /// The ephemeral public key, X9.63 (0x04 || x || y), base64.
    public let epk: String
    public let iv: String
    /// K sealed with AES-GCM, ciphertext followed by its tag, base64.
    public let wrapped: String
    /// True when the device key is the one only Face ID can use.
    public let lock: Bool

    public init(v: Int = 1, epk: String, iv: String, wrapped: String, lock: Bool) {
        self.v = v
        self.epk = epk
        self.iv = iv
        self.wrapped = wrapped
        self.lock = lock
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> WrappedKey {
        guard let key = try? JSONDecoder().decode(WrappedKey.self, from: data), key.v == 1 else {
            throw DataCipherError.damaged
        }
        return key
    }
}

public enum DataVault {
    static let dataInfo = Data("Renewed Mind saved data v1".utf8)
    static let keyInfo = Data("Renewed Mind data key v1".utf8)
    static let dataAAD = Data("data".utf8)
    static let salt = Data(count: 32)

    /// A new random 32-byte data key.
    public static func newDataKey() -> SymmetricKey { SymmetricKey(size: .bits256) }

    static func fileKey(_ k: SymmetricKey) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: k, salt: salt, info: dataInfo, outputByteCount: 32)
    }

    static func wrappingKey(_ shared: SharedSecret) -> SymmetricKey {
        shared.hkdfDerivedSymmetricKey(using: SHA256.self, salt: salt, sharedInfo: keyInfo, outputByteCount: 32)
    }

    /// The plain bytes sealed as a v1 record file.
    public static func seal(_ plain: Data, with k: SymmetricKey) throws -> Data {
        let (iv, sealed) = try sealGCM(plain, key: fileKey(k), aad: dataAAD)
        return try SealedRecord(iv: iv.base64EncodedString(), data: sealed.base64EncodedString()).encoded()
    }

    /// A v1 record file opened to its plain bytes. Any failure is `.damaged`.
    public static func open(_ file: Data, with k: SymmetricKey) throws -> Data {
        guard let record = SealedRecord.read(file), let iv = Data(base64Encoded: record.iv),
              let sealed = Data(base64Encoded: record.data) else { throw DataCipherError.damaged }
        return try openGCM(sealed, iv: iv, key: fileKey(k), aad: dataAAD)
    }

    /// K wrapped for a device's public key.
    public static func wrap(_ k: SymmetricKey, for device: P256.KeyAgreement.PublicKey, lock: Bool) throws -> WrappedKey {
        let ephemeral = P256.KeyAgreement.PrivateKey()
        let shared = try ephemeral.sharedSecretFromKeyAgreement(with: device)
        let raw = k.withUnsafeBytes { Data($0) }
        let (iv, sealed) = try sealGCM(raw, key: wrappingKey(shared))
        return WrappedKey(epk: ephemeral.publicKey.x963Representation.base64EncodedString(),
                          iv: iv.base64EncodedString(), wrapped: sealed.base64EncodedString(), lock: lock)
    }

    /// K from its wrap. A device key that cannot be used now (Face ID cancelled) is `.unavailable`;
    /// a wrap that does not open with the key is `.damaged`.
    public static func unwrap(_ wrapped: WrappedKey, with device: DeviceKeyAgreement) throws -> SymmetricKey {
        guard let epkData = Data(base64Encoded: wrapped.epk), let iv = Data(base64Encoded: wrapped.iv),
              let sealed = Data(base64Encoded: wrapped.wrapped),
              let epk = try? P256.KeyAgreement.PublicKey(x963Representation: epkData) else { throw DataCipherError.damaged }
        let shared: SharedSecret
        do {
            shared = try device.sharedSecret(with: epk)
        } catch let error as DataCipherError {
            throw error
        } catch {
            throw DataCipherError.unavailable
        }
        let raw = try openGCM(sealed, iv: iv, key: wrappingKey(shared))
        guard raw.count == 32 else { throw DataCipherError.damaged }
        return SymmetricKey(data: raw)
    }

    /// AES-GCM as WebCrypto writes it: a 12-byte iv, and the ciphertext with its 16-byte tag at the end.
    static func sealGCM(_ plain: Data, key: SymmetricKey, aad: Data = Data()) throws -> (iv: Data, sealed: Data) {
        let nonce = AES.GCM.Nonce()
        let box = try AES.GCM.seal(plain, using: key, nonce: nonce, authenticating: aad)
        return (nonce.withUnsafeBytes { Data($0) }, box.ciphertext + box.tag)
    }

    static func openGCM(_ sealed: Data, iv: Data, key: SymmetricKey, aad: Data = Data()) throws -> Data {
        guard iv.count == 12, sealed.count >= 16 else { throw DataCipherError.damaged }
        do {
            let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: iv), ciphertext: sealed.dropLast(16),
                                            tag: sealed.suffix(16))
            return try AES.GCM.open(box, using: key, authenticating: aad)
        } catch { throw DataCipherError.damaged }
    }
}

/// The cipher the store uses once K is open. K stays in memory only.
public struct VaultCipher: DataCipher, @unchecked Sendable {
    public let key: SymmetricKey

    public init(key: SymmetricKey) { self.key = key }

    public func seal(_ plain: Data) throws -> Data { try DataVault.seal(plain, with: key) }
    public func open(_ record: Data) throws -> Data { try DataVault.open(record, with: key) }
}
#endif
