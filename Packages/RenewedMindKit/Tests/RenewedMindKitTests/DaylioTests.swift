import XCTest
@testable import RenewedMindKit

final class ZipReaderTests: XCTestCase {
    private let small = Array("hello hello hello daylio".utf8)
    private var text: [UInt8] {
        Array((0..<200).map { "The quick brown fox jumps over the lazy dog \($0 % 17).\n" }.joined().utf8)
    }

    private func b64(_ s: String) -> [UInt8] { [UInt8](Data(base64Encoded: s)!) }

    func testInflateStoredBlock() throws {
        XCTAssertEqual(try Inflate.inflate(b64("ARgA5/9oZWxsbyBoZWxsbyBoZWxsbyBkYXlsaW8=")), small)
    }

    func testInflateFixedBlock() throws {
        XCTAssertEqual(try Inflate.inflate(b64("y0jNyclXyEAiUxIrczLzAQ==")), small)
    }

    func testInflateDynamicBlock() throws {
        let dynamic = "7dO3EQJREARRnyg2AopFk8clgDg0fDg4VPSQQls4bU97U6/a1nFtd8tDLJryPMe6vGLfni63KI+6iftvPs4/71iVTfS6nQrkyfI+ywcsH7J8xPIxyycsn7J8Bm+it8JfEx6b8NmE1yb8NuG5KlGJSlSiEpWoRCUqUYlKVKISlahEJSpRiUpUohKVqEQlKlGJSlSiEpWoRCUq+YeSLw=="
        XCTAssertEqual(try Inflate.inflate(b64(dynamic)), text)
    }

    func testDeflatedZipEntry() throws {
        let zip = "UEsDBBQAAAAIAJ2zll2jHNrXnQAAAAglAAAJAAAAaGVsbG8udHh07dO3EQJREARRnyg2AopFk8clgDg0fDg4VPSQQls4bU97U6/a1nFtd8tDLJryPMe6vGLfni63KI+6iftvPs4/71iVTfS6nQrkyfI+ywcsH7J8xPIxyycsn7J8Bm+it8JfEx6b8NmE1yb8NuG5KlGJSlSiEpWoRCUqUYlKVKISlahEJSpRiUpUohKVqEQlKlGJSlSiEpWoRCUq+YeSL1BLAQIUAxQAAAAIAJ2zll2jHNrXnQAAAAglAAAJAAAAAAAAAAAAAACAAQAAAABoZWxsby50eHRQSwUGAAAAAAEAAQA3AAAAxAAAAAAA"
        let reader = try ZipReader(data: Data(base64Encoded: zip)!)
        let entry = try XCTUnwrap(reader.entry(named: "hello.txt"))
        XCTAssertEqual([UInt8](try reader.contents(of: entry)), text)
    }

    func testStoredZipRoundTrip() throws {
        let zip = DaylioSample.storedZip(name: "a.txt", contents: Data(small))
        let reader = try ZipReader(data: zip)
        XCTAssertEqual([UInt8](try reader.contents(of: reader.entries[0])), small)
    }

    func testCorruptInput() throws {
        XCTAssertThrowsError(try Inflate.inflate([0xFF, 0xFF, 0xFF]))
        XCTAssertThrowsError(try Inflate.inflate(Array(b64("y0jNyclXyEAiUxIrczLzAQ==").prefix(5))))
        XCTAssertThrowsError(try ZipReader(data: Data([1, 2, 3])))
        var zip = [UInt8](DaylioSample.storedZip(name: "a.txt", contents: Data(small)))
        zip[30 + 5 + 2] ^= 0xFF  // flip a content byte
        let reader = try XCTUnwrap(try? ZipReader(data: Data(zip)))
        XCTAssertThrowsError(try reader.contents(of: reader.entries[0])) {
            XCTAssertEqual($0 as? ZipError, .checksumMismatch)
        }
    }

    func testCRC32() {
        XCTAssertEqual(CRC32.checksum(Array("123456789".utf8)), 0xCBF4_3926)
    }
}

final class DaylioTests: XCTestCase {
    let calendar = TestSupport.calendar()

    /// Hand-checked sample: January moods 5, 4, 3, 4 on four days in a row; February 2, 2, 2 on Mondays;
    /// one entry with an unknown mood id.
    var items: [DaylioSample.Item] {
        [
            .init(year: 2026, month: 1, day: 5, hour: 9, minute: 12, moodID: 6, tagIDs: [1, 2]),  // Mon, calm → 5
            .init(year: 2026, month: 1, day: 6, hour: 13, moodID: 2, tagIDs: [1]),                // Tue → 4
            .init(year: 2026, month: 1, day: 7, hour: 18, moodID: 3, tagIDs: [1]),                // Wed → 3
            .init(year: 2026, month: 1, day: 8, hour: 23, moodID: 2, tagIDs: [3]),                // Thu → 4
            .init(year: 2026, month: 2, day: 2, hour: 9, moodID: 4, tagIDs: [2]),                 // Mon → 2
            .init(year: 2026, month: 2, day: 9, hour: 9, moodID: 4),                              // Mon → 2
            .init(year: 2026, month: 2, day: 16, hour: 9, moodID: 4),                             // Mon → 2
            .init(year: 2026, month: 2, day: 20, hour: 9, moodID: 99),                            // unknown
        ]
    }

    func sample(_ packaging: DaylioSample.Packaging = .iOS) -> Data {
        DaylioSample.backup(DaylioSample.json(items, goalCheckIns: 517, goalSuccessWeeks: 40, achievementsUnlocked: 3,
                                              achievementsLocked: 2, longestChain: 9, calendar: calendar),
                            packaging: packaging)
    }

    // REQ-02, REQ-04..07
    func testIOSBackup() throws {
        let backup = try DaylioBackup.parse(sample(.iOS))
        XCTAssertEqual(backup.entries.count, 8)
        let checkIns = backup.checkIns(calendar: calendar)
        XCTAssertEqual(checkIns.count, 7)
        XCTAssertEqual(backup.skippedCount(calendar: calendar), 1)
        XCTAssertEqual(checkIns.map(\.mood), [5, 4, 3, 4, 2, 2, 2])
        let first = checkIns[0]
        XCTAssertEqual(first.date, TestSupport.date(2026, 1, 5, 9, 12, calendar: calendar))
        XCTAssertEqual(first.tags, ["walk", "family"])
        XCTAssertTrue(first.isFromDaylio)
    }

    // REQ-03
    func testAndroidAndPlainBackupsMatch() throws {
        let ios = try DaylioBackup.parse(sample(.iOS)).checkIns(calendar: calendar)
        for packaging in [DaylioSample.Packaging.android, .plainJSON] {
            let other = try DaylioBackup.parse(sample(packaging)).checkIns(calendar: calendar)
            XCTAssertEqual(other.map(\.date), ios.map(\.date))
            XCTAssertEqual(other.map(\.mood), ios.map(\.mood))
            XCTAssertEqual(other.map(\.externalID), ios.map(\.externalID))
        }
    }

    // REQ-04, REQ-05
    func testMoodMapping() throws {
        let backup = try DaylioBackup.parse(sample())
        XCTAssertEqual((1...6).map { backup.mood(forMoodID: $0) }, [5, 4, 3, 2, 1, 5])
        XCTAssertNil(backup.mood(forMoodID: 99))
        var noMoods = backup
        noMoods.moodGroups = [:]
        XCTAssertEqual(noMoods.mood(forMoodID: 2), 4, "falls back to the id as a group")
    }

    // REQ-08
    func testReimportAddsNothing() throws {
        var data = AppData()
        data.checkIns.append(CheckIn(mood: 3))
        let first = try data.importDaylio(sample(), calendar: calendar)
        XCTAssertEqual(first.added, 7)
        XCTAssertEqual(first.skipped, 1)
        let second = try data.importDaylio(sample(.android), calendar: calendar)
        XCTAssertEqual(second.added, 0)
        XCTAssertEqual(second.alreadyImported, 7)
        XCTAssertEqual(data.checkIns.count, 8)
        XCTAssertEqual(data.daylio?.goalCheckIns, 517)
    }

    // REQ-10
    func testBadFilesLeaveDataUnchanged() {
        var data = AppData()
        data.checkIns.append(CheckIn(mood: 3))
        let before = data
        let valid = [UInt8](sample())
        var badCRC = [UInt8](DaylioSample.storedZip(name: "backup.daylio", contents: Data("{\"dayEntries\":[]}".utf8)))
        badCRC[30 + 13 + 3] ^= 0x01
        let cases: [(Data, DaylioImportError)] = [
            (Data((0..<512).map { UInt8(($0 * 37 + 11) % 256) }), .notABackup),
            (Data(valid.prefix(valid.count / 2)), .unreadableArchive),
            (Data(badCRC), .unreadableArchive),
            (Data("{\"version\": 19}".utf8), .missingEntries),
            (DaylioSample.storedZip(name: "photo.jpg", contents: Data([1, 2])), .notABackup),
        ]
        for (file, expected) in cases {
            XCTAssertThrowsError(try data.importDaylio(file, calendar: calendar)) {
                XCTAssertEqual($0 as? DaylioImportError, expected)
            }
            XCTAssertEqual(data, before)
        }
    }

    func testOldSavedDataStillDecodes() throws {
        let old = """
        {"schemaVersion":1,"checkIns":[{"id":"\(UUID().uuidString)","date":0,"mood":4,"factors":[],"note":""}]}
        """
        let data = try JSONDecoder().decode(AppData.self, from: Data(old.utf8))
        XCTAssertEqual(data.checkIns.count, 1)
        XCTAssertNil(data.checkIns[0].tags)
        XCTAssertNil(data.checkIns[0].externalID)
        XCTAssertNil(data.daylio)
        XCTAssertFalse(data.hasDaylioEntries)
    }

    func testDaylioFieldsRoundTrip() throws {
        var data = AppData()
        try data.importDaylio(sample(), calendar: calendar)
        let decoded = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(data))
        XCTAssertEqual(decoded, data)
        XCTAssertTrue(decoded.hasDaylioEntries)
    }

    func testRepeatedEntryInOneBackupIsKept() throws {
        var twice = items
        twice.append(items[0])
        var data = AppData()
        let file = DaylioSample.backup(DaylioSample.json(twice, calendar: calendar))
        XCTAssertEqual(try data.importDaylio(file, calendar: calendar).added, 8)
        XCTAssertEqual(try data.importDaylio(file, calendar: calendar).added, 0)
    }

    func testOutOfRangeFieldsAreSkipped() throws {
        var json = DaylioSample.json(Array(items.prefix(2)), calendar: calendar)
        var entries = json["dayEntries"] as! [[String: Any]]
        entries[1]["month"] = 12
        var bad = entries[0]; bad["day"] = 31; bad["month"] = 1; bad["datetime"] = 1  // 31 February
        entries.append(bad)
        json["dayEntries"] = entries
        var data = AppData()
        let result = try data.importDaylio(DaylioSample.backup(json), calendar: calendar)
        XCTAssertEqual(result.added, 1)
        XCTAssertEqual(result.skipped, 2)
    }

    func testOlderBackupKeepsNewerSummary() throws {
        var data = AppData()
        try data.importDaylio(sample(), calendar: calendar)
        let older = DaylioSample.backup(DaylioSample.json(Array(items.prefix(1)), goalCheckIns: 1, calendar: calendar))
        try data.importDaylio(older, calendar: calendar)
        XCTAssertEqual(data.daylio?.goalCheckIns, 517)
    }

    func testReportIgnoresOutOfRangeMood() {
        var bad = CheckIn(mood: 3, externalID: "daylio-1-1")
        bad.mood = 9
        XCTAssertEqual(DaylioReport.make(checkIns: [bad, CheckIn(mood: 4, externalID: "daylio-2-2")], summary: nil)?.moodCounts,
                       [0, 0, 0, 1, 0])
    }

    func testNotesBecomePlainText() {
        XCTAssertEqual(DaylioBackup.plainText("<p>Good <b>day</b> &amp; rest</p>"), "Good day & rest")
        XCTAssertEqual(DaylioBackup.plainText("a<br/>b<BR />c"), "a\nb\nc")
    }

    // MARK: Report (REQ-14..27)

    func report() throws -> DaylioReport {
        var data = AppData()
        data.checkIns.append(CheckIn(date: TestSupport.date(2026, 1, 20, calendar: calendar), mood: 1))  // not Daylio
        try data.importDaylio(sample(), calendar: calendar)
        return try XCTUnwrap(DaylioReport.make(checkIns: data.checkIns, summary: data.daylio, calendar: calendar))
    }

    func testOverview() throws {
        let r = try report()
        XCTAssertEqual(r.entryCount, 7)
        XCTAssertEqual(r.daysLogged, 7)
        XCTAssertEqual(r.firstDate, TestSupport.date(2026, 1, 5, 9, 12, calendar: calendar))
        XCTAssertEqual(r.lastDate, TestSupport.date(2026, 2, 16, 9, 0, calendar: calendar))
        XCTAssertEqual(r.averageMood, 22.0 / 7, accuracy: 1e-9)
        XCTAssertEqual(r.longestRun, 4)
        XCTAssertEqual(r.daylioLongestChain, 9)
    }

    func testMonthlyMoodAndCounts() throws {
        let r = try report()
        XCTAssertEqual(r.monthlyMood.map(\.value), [4.0, 2.0])
        XCTAssertEqual(r.monthlyMood.first?.month, TestSupport.date(2026, 1, 1, 0, 0, calendar: calendar))
        XCTAssertEqual(r.moodCounts, [0, 3, 1, 2, 1])
    }

    func testYearInPixels() throws {
        let r = try report()
        XCTAssertEqual(r.yearPixels.map(\.year), [2026])
        XCTAssertEqual(r.yearPixels[0].days.count, 7)
        XCTAssertEqual(r.yearPixels[0].days[TestSupport.date(2026, 1, 7, 0, 0, calendar: calendar)], 3)
        XCTAssertNil(r.yearPixels[0].days[TestSupport.date(2026, 1, 9, 0, 0, calendar: calendar)])
    }

    func testStability() throws {
        let r = try report()
        // Daily 5,4,3,4,2,2,2 → squared steps 1,1,1,4,0,0 → MSSD 7/6 → (1 − 7/24) × 100 = 70.8
        XCTAssertEqual(r.stability?.mssd ?? -1, 7.0 / 6, accuracy: 1e-9)
        XCTAssertEqual(r.stability?.score, 71)
        // January: MSSD 1 → 75. February has 3 days → no score (REQ-21).
        XCTAssertEqual(r.monthlyStability.map(\.value), [75])
        XCTAssertTrue(DaylioReport.stabilityNote.contains("not public"))
    }

    func testSteadyMoodIsFullyStable() {
        let daily = (1...5).map { DailyMood(day: Date(timeIntervalSince1970: Double($0) * 86_400), average: 4) }
        XCTAssertEqual(DaylioReport.stability(daily)?.score, 100)
        XCTAssertNil(DaylioReport.stability(Array(daily.prefix(3))))
    }

    func testWeekdaysAndTimeOfDay() throws {
        let r = try report()
        func average(_ weekday: Int) -> Double? { r.weekdays.first { $0.weekday == weekday }?.average }
        XCTAssertEqual(average(2), 2.75)
        XCTAssertEqual(average(3), 4)
        XCTAssertEqual(average(4), 3)
        XCTAssertEqual(average(5), 4)
        XCTAssertNil(average(6))
        XCTAssertEqual(r.weekdays.count, 7)
        XCTAssertEqual(r.timesOfDay.map(\.average), [2.75, 4, 3, 4])
        XCTAssertEqual(DaylioReport.TimeOfDay.of(hour: 4), .night)
        XCTAssertEqual(DaylioReport.TimeOfDay.of(hour: 5), .morning)
    }

    func testActivities() throws {
        let r = try report()
        // walk: 3 uses (5, 4, 3); family used twice → not listed (REQ-25).
        XCTAssertEqual(r.activities.map(\.name), ["walk"])
        XCTAssertEqual(r.activities[0].withAverage, 4)
        XCTAssertEqual(r.activities[0].withoutAverage, 2.5)
    }

    func testGoalsAndAchievements() throws {
        let r = try report()
        XCTAssertEqual(r.summary?.goalCheckIns, 517)
        XCTAssertEqual(r.summary?.goalSuccessWeeks, 40)
        XCTAssertEqual(r.summary?.achievementsUnlocked, 3)
        XCTAssertEqual(r.summary?.achievementsTotal, 5)
    }

    func testNoDaylioEntriesNoReport() {
        XCTAssertNil(DaylioReport.make(checkIns: [CheckIn(mood: 3)], summary: nil))
    }

    func testStandardSampleImports() throws {
        var data = AppData()
        let result = try data.importDaylio(DaylioSample.standard(calendar: calendar), calendar: calendar)
        XCTAssertEqual(result.added, 60)
        XCTAssertNotNil(DaylioReport.make(checkIns: data.checkIns, summary: data.daylio, calendar: calendar)?.stability)
    }
}

/// Opt-in check against a real backup: `DAYLIO_BACKUP=<path> swift test --filter DaylioRealBackupTests`.
/// Expected values are optional and come from the environment, never from this file:
/// DAYLIO_EXPECT_ENTRIES, DAYLIO_EXPECT_MOODS ("a,b,c,d,e" for moods 5…1), DAYLIO_EXPECT_FIRST, DAYLIO_EXPECT_LAST (yyyy-MM-dd).
/// Prints counts only, never entry contents.
final class DaylioRealBackupTests: XCTestCase {
    func testRealBackup() throws {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["DAYLIO_BACKUP"] else {
            throw XCTSkip("Set DAYLIO_BACKUP to a Daylio backup file to run this test.")
        }
        let calendar = TestSupport.calendar()
        let file = try Data(contentsOf: URL(fileURLWithPath: path))
        var data = AppData()
        let result = try data.importDaylio(file, calendar: calendar)
        let report = try XCTUnwrap(DaylioReport.make(checkIns: data.checkIns, summary: data.daylio, calendar: calendar))
        print("Daylio real backup: entries \(report.entryCount), days \(report.daysLogged), skipped \(result.skipped)")
        XCTAssertGreaterThan(result.added, 0)
        if let expected = env["DAYLIO_EXPECT_ENTRIES"].flatMap(Int.init) { XCTAssertEqual(result.added, expected) }
        if let moods = env["DAYLIO_EXPECT_MOODS"] {
            XCTAssertEqual(Array(report.moodCounts.reversed()), moods.split(separator: ",").compactMap { Int($0) })
        }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        if let first = env["DAYLIO_EXPECT_FIRST"] { XCTAssertEqual(formatter.string(from: report.firstDate), first) }
        if let last = env["DAYLIO_EXPECT_LAST"] { XCTAssertEqual(formatter.string(from: report.lastDate), last) }
        XCTAssertEqual(try data.importDaylio(file, calendar: calendar).added, 0)
    }
}
