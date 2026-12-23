#if canImport(CryptoKit) && canImport(CommonCrypto)
import Foundation
import CryptoKit
import CommonCrypto

/// A Daylio backup sealed with a passphrase, the way Basic Bodice seals its class notes: the key is PBKDF2-SHA256 of
/// the passphrase, the backup is AES-256-GCM with the ciphertext followed by its 16-byte tag (WebCrypto layout).
/// File: {"v":1,"kdf":{"name":"PBKDF2","hash":"SHA-256","iterations","salt"},"iv","data"} (base64).
/// Made by Tools/seal_daylio.py; only the passphrase opens it.
public enum SealedDaylioBackup {
    public enum OpenError: Error, Equatable, LocalizedError, Sendable {
        case notSealed
        case wrongPassphrase

        public var errorDescription: String? {
            switch self {
            case .notSealed: return "The bundled backup couldn't be read."
            case .wrongPassphrase: return "Wrong passphrase."
            }
        }
    }

    static let aad = Data("Renewed Mind Daylio backup v1".utf8)

    private struct Record: Decodable {
        struct KDF: Decodable { let name: String; let hash: String; let iterations: Int; let salt: String }
        let v: Int
        let kdf: KDF
        let iv: String
        let data: String
    }

    /// The backup bundled with the app, if there is one.
    public static func bundled(in bundle: Bundle = .main) -> Data? {
        bundle.url(forResource: "daylio-backup.enc", withExtension: "json").flatMap { try? Data(contentsOf: $0) }
    }

    /// The Daylio backup's bytes (a .daylio file), ready for `AppData.importDaylio`.
    public static func open(_ file: Data, passphrase: String) throws -> Data {
        guard let r = try? JSONDecoder().decode(Record.self, from: file), r.v == 1,
              r.kdf.name == "PBKDF2", r.kdf.hash == "SHA-256", (1...10_000_000).contains(r.kdf.iterations),
              let salt = Data(base64Encoded: r.kdf.salt), let iv = Data(base64Encoded: r.iv),
              let sealed = Data(base64Encoded: r.data), iv.count == 12, sealed.count >= 16
        else { throw OpenError.notSealed }
        let key = try pbkdf2(passphrase, salt: salt, iterations: r.kdf.iterations)
        do {
            let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: iv), ciphertext: sealed.dropLast(16), tag: sealed.suffix(16))
            return try AES.GCM.open(box, using: key, authenticating: aad)
        } catch {
            throw OpenError.wrongPassphrase
        }
    }

    static func pbkdf2(_ passphrase: String, salt: Data, iterations: Int) throws -> SymmetricKey {
        let password = Array(passphrase.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
        var out = [UInt8](repeating: 0, count: 32)
        let status = salt.withUnsafeBytes { s in
            password.withUnsafeBufferPointer { p in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                                     p.baseAddress.map { UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self) }, p.count,
                                     s.bindMemory(to: UInt8.self).baseAddress, s.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(iterations), &out, out.count)
            }
        }
        guard status == kCCSuccess else { throw OpenError.notSealed }
        return SymmetricKey(data: out)
    }
}
#endif
