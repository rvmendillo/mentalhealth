#if canImport(CryptoKit) && canImport(CommonCrypto)
import XCTest
@testable import RenewedMindKit

/// Test vector made with Python `cryptography` (PBKDF2HMAC SHA-256 + AESGCM), the same as Tools/seal_daylio.py.
final class SealedDaylioBackupTests: XCTestCase {
    let vector = Data(#"{"v": 1, "kdf": {"name": "PBKDF2", "hash": "SHA-256", "iterations": 1000, "salt": "AAECAwQFBgcICQoLDA0ODw=="}, "iv": "AAECAwQFBgcICQoL", "data": "qwOaOFs/Oau+rLxwx4R70SjcRbczXT/pTlcafw=="}"#.utf8)

    func testOpensWithPassphrase() throws {
        XCTAssertEqual(try SealedDaylioBackup.open(vector, passphrase: "correct horse battery"), Data("hello daylio".utf8))
        XCTAssertEqual(try SealedDaylioBackup.open(vector, passphrase: "  correct horse battery\n"), Data("hello daylio".utf8), "Trims pasted whitespace")
    }

    func testWrongPassphrase() {
        XCTAssertThrowsError(try SealedDaylioBackup.open(vector, passphrase: "wrong")) {
            XCTAssertEqual($0 as? SealedDaylioBackup.OpenError, .wrongPassphrase)
        }
    }

    func testNotSealed() {
        XCTAssertThrowsError(try SealedDaylioBackup.open(Data("{}".utf8), passphrase: "x")) {
            XCTAssertEqual($0 as? SealedDaylioBackup.OpenError, .notSealed)
        }
    }
}
#endif
