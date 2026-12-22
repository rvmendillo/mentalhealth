#if canImport(CryptoKit)
import XCTest
import CryptoKit
@testable import RenewedMindKit

/// A device key that cannot be used right now, as when Face ID is cancelled.
private struct CancelledKey: DeviceKeyAgreement {
    struct Cancelled: Error {}
    let publicKey: P256.KeyAgreement.PublicKey
    func sharedSecret(with publicKey: P256.KeyAgreement.PublicKey) throws -> SharedSecret { throw Cancelled() }
}

final class DataVaultTests: XCTestCase {
    private let fixed = DataVaultTests.makeSample()
    private func sample() -> AppData { fixed }

    private static func makeSample() -> AppData {
        var data = AppData()
        data.journal.append(JournalEntry(practiceID: "three-good-things", responses: ["Secret sunrise", "Coffee", "Call"]))
        return data
    }

    // REQ-01, REQ-05
    func testSaveLoadRoundTrip() throws {
        let device = P256.KeyAgreement.PrivateKey()
        let k = DataVault.newDataKey()
        let wrap = try WrappedKey.decode(try DataVault.wrap(k, for: device.publicKey, lock: false).encoded())
        let url = TestSupport.temporaryURL()
        try DataStore(fileURL: url, cipher: VaultCipher(key: k)).save(sample())
        let bytes = try Data(contentsOf: url)
        XCTAssertNil(String(data: bytes, encoding: .utf8)?.range(of: "Secret sunrise"))
        let opened = try DataVault.unwrap(wrap, with: device)
        let (loaded, outcome) = DataStore(fileURL: url, cipher: VaultCipher(key: opened)).load()
        XCTAssertEqual(outcome, .loaded)
        XCTAssertEqual(loaded, sample())
    }

    func testWebCryptoLayout() throws {
        let k = DataVault.newDataKey()
        let file = try DataVault.seal(Data("hello".utf8), with: k)
        let record = try XCTUnwrap(SealedRecord.read(file))
        XCTAssertEqual(Data(base64Encoded: record.iv)?.count, 12)
        XCTAssertEqual(Data(base64Encoded: record.data)?.count, 5 + 16, "ciphertext followed by its 16-byte tag")
        XCTAssertEqual(try DataVault.open(file, with: k), Data("hello".utf8))
    }

    // REQ-03
    func testOtherDeviceKeyFails() throws {
        let k = DataVault.newDataKey()
        let wrap = try DataVault.wrap(k, for: P256.KeyAgreement.PrivateKey().publicKey, lock: false)
        XCTAssertThrowsError(try DataVault.unwrap(wrap, with: P256.KeyAgreement.PrivateKey())) {
            XCTAssertEqual($0 as? DataCipherError, .damaged)
        }
    }

    // REQ-06, REQ-09
    func testRewrapOpensWithNewKeyOnly() throws {
        let a = P256.KeyAgreement.PrivateKey(), b = P256.KeyAgreement.PrivateKey()
        let k = DataVault.newDataKey()
        let wrapA = try DataVault.wrap(k, for: a.publicKey, lock: false)
        let wrapB = try DataVault.wrap(try DataVault.unwrap(wrapA, with: a), for: b.publicKey, lock: true)
        XCTAssertTrue(wrapB.lock)
        let fromB = try DataVault.unwrap(wrapB, with: b)
        XCTAssertEqual(fromB.withUnsafeBytes { Data($0) }, k.withUnsafeBytes { Data($0) })
        XCTAssertThrowsError(try DataVault.unwrap(wrapB, with: a))
        let back = try DataVault.wrap(fromB, for: a.publicKey, lock: false)
        XCTAssertNoThrow(try DataVault.unwrap(back, with: a))
    }

    // REQ-08
    func testCancelledDeviceKeyIsUnavailable() throws {
        let device = P256.KeyAgreement.PrivateKey()
        let wrap = try DataVault.wrap(DataVault.newDataKey(), for: device.publicKey, lock: true)
        XCTAssertThrowsError(try DataVault.unwrap(wrap, with: CancelledKey(publicKey: device.publicKey))) {
            XCTAssertEqual($0 as? DataCipherError, .unavailable)
        }
    }

    // REQ-11
    func testTamperedFileMovedAside() throws {
        let k = DataVault.newDataKey()
        let url = TestSupport.temporaryURL()
        try DataStore(fileURL: url, cipher: VaultCipher(key: k)).save(sample())
        var record = try XCTUnwrap(SealedRecord.read(try Data(contentsOf: url)))
        var bytes = try XCTUnwrap(Data(base64Encoded: record.data))
        bytes[0] ^= 0x01
        record = SealedRecord(iv: record.iv, data: bytes.base64EncodedString())
        try record.encoded().write(to: url)
        let (data, outcome) = DataStore(fileURL: url, cipher: VaultCipher(key: k)).load()
        guard case .recoveredFromCorruption = outcome else { return XCTFail("expected recovery") }
        XCTAssertTrue(data.journal.isEmpty)
    }

    func testDamagedWrap() {
        let bad = WrappedKey(epk: "AAAA", iv: "AAAA", wrapped: "AAAA", lock: false)
        XCTAssertThrowsError(try DataVault.unwrap(bad, with: P256.KeyAgreement.PrivateKey())) {
            XCTAssertEqual($0 as? DataCipherError, .damaged)
        }
        XCTAssertThrowsError(try WrappedKey.decode(Data("{}".utf8)))
    }
}
#endif
