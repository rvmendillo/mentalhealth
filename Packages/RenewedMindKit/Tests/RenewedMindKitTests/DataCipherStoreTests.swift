import XCTest
@testable import RenewedMindKit

/// A stand-in cipher for Linux (no CryptoKit): writes a v1 record with the bytes reversed, base64.
private struct FakeCipher: DataCipher {
    var failOpen: DataCipherError?

    func seal(_ plain: Data) throws -> Data {
        try SealedRecord(iv: "AAAAAAAAAAAAAAAA", data: Data(plain.reversed()).base64EncodedString()).encoded()
    }

    func open(_ record: Data) throws -> Data {
        if let failOpen { throw failOpen }
        guard let r = SealedRecord.read(record), let d = Data(base64Encoded: r.data) else { throw DataCipherError.damaged }
        return Data(d.reversed())
    }
}

final class DataCipherStoreTests: XCTestCase {
    private let fixed = DataCipherStoreTests.makeSample()
    private func sample() -> AppData { fixed }

    private static func makeSample() -> AppData {
        var data = AppData()
        data.profile.name = "Grace"
        data.journal.append(JournalEntry(practiceID: "three-good-things", responses: ["Secret sunrise", "Coffee", "Call"]))
        return data
    }

    // REQ-01: the file is a v1 record and the text is absent.
    func testSaveWithCipherWritesRecord() throws {
        let url = TestSupport.temporaryURL()
        let store = DataStore(fileURL: url, cipher: FakeCipher())
        try store.save(sample())
        let bytes = try Data(contentsOf: url)
        XCTAssertNotNil(SealedRecord.read(bytes))
        XCTAssertNil(String(data: bytes, encoding: .utf8)?.range(of: "Secret sunrise"))
        let (loaded, outcome) = store.load()
        XCTAssertEqual(outcome, .loaded)
        XCTAssertEqual(loaded, sample())
    }

    // REQ-10: plain JSON loads; the next save is sealed.
    func testLegacyPlainFileMigrates() throws {
        let url = TestSupport.temporaryURL()
        try DataStore(fileURL: url).save(sample())
        XCTAssertNil(SealedRecord.read(try Data(contentsOf: url)))
        let store = DataStore(fileURL: url, cipher: FakeCipher())
        let (loaded, outcome) = store.load()
        XCTAssertEqual(outcome, .loaded)
        XCTAssertEqual(loaded, sample())
        try store.save(loaded)
        XCTAssertNotNil(SealedRecord.read(try Data(contentsOf: url)))
    }

    // REQ-08: a key that cannot be used now leaves the file alone and refuses to overwrite it.
    func testUnavailableKeyKeepsFile() throws {
        let url = TestSupport.temporaryURL()
        try DataStore(fileURL: url, cipher: FakeCipher()).save(sample())
        let before = try Data(contentsOf: url)
        for store in [DataStore(fileURL: url, cipher: FakeCipher(failOpen: .unavailable)), DataStore(fileURL: url)] {
            let (data, outcome) = store.load()
            XCTAssertEqual(outcome, .locked)
            XCTAssertEqual(data, AppData(profile: data.profile), "an empty AppData (createdAt differs per instance)")
            XCTAssertThrowsError(try store.save(AppData()))
            XCTAssertEqual(try Data(contentsOf: url), before, "file untouched")
        }
        let dir = url.deletingLastPathComponent()
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path), ["data.json"])
    }

    // REQ-08: setting a cipher after a locked load still refuses to overwrite the unopened file.
    func testCipherSetAfterLockedLoadStillRefusesSave() throws {
        let url = TestSupport.temporaryURL()
        try DataStore(fileURL: url, cipher: FakeCipher()).save(sample())
        let before = try Data(contentsOf: url)
        let store = DataStore(fileURL: url)
        XCTAssertEqual(store.load().1, .locked)
        store.cipher = FakeCipher()
        XCTAssertThrowsError(try store.save(AppData()))
        XCTAssertEqual(try Data(contentsOf: url), before)
        XCTAssertEqual(store.load().1, .loaded, "a successful load allows saving again")
        XCTAssertNoThrow(try store.save(sample()))
    }

    // A record of a later version is kept, not treated as corrupt.
    func testUnknownRecordVersionIsLocked() throws {
        let url = TestSupport.temporaryURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let bytes = Data(#"{"data":"AAAA","iv":"AAAA","v":2}"#.utf8)
        try bytes.write(to: url)
        let store = DataStore(fileURL: url, cipher: FakeCipher())
        XCTAssertEqual(store.load().1, .locked)
        XCTAssertThrowsError(try store.save(AppData()))
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    // A non-DataCipherError from open keeps the file.
    func testOtherOpenErrorKeepsFile() throws {
        struct Other: Error {}
        struct Throwing: DataCipher {
            func seal(_ plain: Data) throws -> Data { plain }
            func open(_ record: Data) throws -> Data { throw Other() }
        }
        let url = TestSupport.temporaryURL()
        try DataStore(fileURL: url, cipher: FakeCipher()).save(sample())
        XCTAssertEqual(DataStore(fileURL: url, cipher: Throwing()).load().1, .locked)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    // REQ-11: a record that does not open is moved aside and a fresh store starts.
    func testDamagedRecordMovedAside() throws {
        let url = TestSupport.temporaryURL()
        try DataStore(fileURL: url, cipher: FakeCipher()).save(sample())
        let store = DataStore(fileURL: url, cipher: FakeCipher(failOpen: .damaged))
        let (data, outcome) = store.load()
        guard case .recoveredFromCorruption(let backup) = outcome else { return XCTFail("expected recovery") }
        XCTAssertTrue(FileManager.default.fileExists(atPath: backup.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertTrue(data.journal.isEmpty)
        XCTAssertNoThrow(try store.save(AppData()), "a fresh store saves again")
    }

    // REQ-12: the export stays plain JSON.
    func testExportStaysPlain() throws {
        let json = try DataStore.exportJSON(sample())
        XCTAssertNotNil(String(data: json, encoding: .utf8)?.range(of: "Secret sunrise"))
    }
}
