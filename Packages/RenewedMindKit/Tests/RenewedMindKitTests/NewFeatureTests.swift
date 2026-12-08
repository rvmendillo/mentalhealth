import XCTest
@testable import RenewedMindKit

final class AffirmationSourceTests: XCTestCase {
    /// Affirmations must name the source of strength (God, Christ, the Spirit), not self-generated power.
    func testEveryAffirmationNamesItsSourceInGod() throws {
        let source = try NSRegularExpression(pattern: #"\b(God|God's|Christ|Christ's|Jesus|Lord|Spirit|Father|Shepherd|His|He|Him)\b"#)
        for a in TestSupport.library.affirmations {
            let range = NSRange(a.affirmation.startIndex..., in: a.affirmation)
            XCTAssertNotNil(source.firstMatch(in: a.affirmation, range: range), "\(a.id): \(a.affirmation)")
        }
    }

    /// Our own wording names "Almighty God", "Christ", or "Jesus", never a bare "Lord" (Scripture quotes are untouched).
    func testAffirmationsNameAlmightyGodOrChrist() {
        for a in TestSupport.library.affirmations {
            let text = a.affirmation
            XCTAssertTrue(text.contains("Almighty God") || text.contains("Christ") || text.contains("Jesus"), "\(a.id): \(text)")
            XCTAssertFalse(text.contains("Lord"), "\(a.id): \(text)")
        }
    }

    func testNoSelfSufficientSlogans() {
        for a in TestSupport.library.affirmations {
            let lower = a.affirmation.lowercased()
            for slogan in ["i am strong, confident", "i am enough", "i manifest", "the universe"] {
                XCTAssertFalse(lower.contains(slogan), "\(a.id)")
            }
        }
    }
}

final class EnergyModelTests: XCTestCase {
    let library = TestSupport.library
    let cal = TestSupport.calendar()

    func testSleepRechargeCurve() {
        XCTAssertEqual(EnergyModel.sleepRecharge(hours: 0), 0)
        XCTAssertEqual(EnergyModel.sleepRecharge(hours: 3.5), 23)
        XCTAssertEqual(EnergyModel.sleepRecharge(hours: 7), 45)
        XCTAssertEqual(EnergyModel.sleepRecharge(hours: 9), 45)
        XCTAssertEqual(EnergyModel.sleepRecharge(hours: 11), 35)
        XCTAssertEqual(EnergyModel.sleepRecharge(hours: 20), 30)
    }

    func testWellRestedCalmDayIsHigh() {
        let day = TestSupport.date(2026, 12, 1, 9, calendar: cal)
        var data = AppData()
        data.checkIns = [CheckIn(date: day, mood: 4, factors: [.prayed], energy: 5, sleepHours: 8, stress: 1)]
        let r = EnergyModel.reading(for: day, data: data, library: library, calendar: cal)
        // 25 + 45 + 20 + 4 + 0 + 3 = 97
        XCTAssertEqual(r.score, 97)
        XCTAssertEqual(r.level, .high)
        XCTAssertFalse(r.isEstimate)
        XCTAssertEqual(r.contributors.reduce(0) { $0 + $1.points }, 97)
    }

    func testShortSleepHighStressIsLow() {
        let day = TestSupport.date(2026, 12, 1, 21, calendar: cal)
        var data = AppData()
        data.checkIns = [CheckIn(date: day, mood: 2, energy: 1, sleepHours: 4, stress: 5)]
        let r = EnergyModel.reading(for: day, data: data, library: library, calendar: cal)
        // 25 + 26 − 20 − 4 − 24 = 3
        XCTAssertEqual(r.score, 3)
        XCTAssertEqual(r.level, .depleted)
    }

    func testRestorativePracticesRecoverAndCap() {
        let day = TestSupport.date(2026, 12, 1, 12, calendar: cal)
        var data = AppData()
        data.checkIns = [CheckIn(date: day, mood: 3, energy: 3, sleepHours: 6, stress: 3)]
        let base = EnergyModel.reading(for: day, data: data, library: library, calendar: cal).score
        for _ in 0..<5 { data.record(session: PracticeSession(date: day, practiceID: "breath-prayer")) }
        let after = EnergyModel.reading(for: day, data: data, library: library, calendar: cal).score
        XCTAssertEqual(after - base, 12, "recovery is capped at +12")
    }

    func testScoreIsClampedAndEstimateFlagged() {
        let day = TestSupport.date(2026, 12, 1, 12, calendar: cal)
        var data = AppData()
        data.checkIns = [CheckIn(date: day, mood: 3)]
        let r = EnergyModel.reading(for: day, data: data, library: library, calendar: cal)
        XCTAssertTrue(r.isEstimate)
        XCTAssertTrue((0...100).contains(r.score))
        for mood in 1...5 { for e in 1...5 { for s in 1...5 { for h in [0.0, 5, 8, 14] {
            data.checkIns = [CheckIn(date: day, mood: mood, factors: CheckInFactor.allCases, energy: e, sleepHours: h, stress: s)]
            XCTAssertTrue((0...100).contains(EnergyModel.reading(for: day, data: data, library: library, calendar: cal).score))
        } } } }
    }

    func testHistoryOnlyIncludesDaysWithCheckIns() {
        let now = TestSupport.date(2026, 12, 10, 12, calendar: cal)
        var data = AppData()
        data.checkIns = [CheckIn(date: now, mood: 3), CheckIn(date: now.addingTimeInterval(-3 * 86_400), mood: 4),
                         CheckIn(date: now.addingTimeInterval(-40 * 86_400), mood: 2)]
        let h = EnergyModel.history(days: 14, data: data, library: library, now: now, calendar: cal)
        XCTAssertEqual(h.count, 2)
        XCTAssertLessThan(h[0].day, h[1].day)
    }

    func testOptionalFieldsAreClampedAndBackwardCompatible() throws {
        let c = CheckIn(mood: 3, energy: 9, sleepHours: -2, stress: 0)
        XCTAssertEqual(c.energy, 5)
        XCTAssertEqual(c.sleepHours, 0)
        XCTAssertEqual(c.stress, 1)
        let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","date":0,"mood":4,"factors":[],"note":""}"#
        let decoded = try DataStore.makeDecoder().decode(CheckIn.self, from: Data(old.utf8))
        XCTAssertNil(decoded.energy)
        XCTAssertNil(decoded.sleepHours)
    }
}

final class MoodStabilityTests: XCTestCase {
    let cal = TestSupport.calendar()

    private func series(_ moods: [Int], now: Date) -> [CheckIn] {
        moods.enumerated().map { i, m in CheckIn(date: now.addingTimeInterval(-Double(moods.count - 1 - i) * 86_400), mood: m) }
    }

    func testNeedsFourDays() {
        let now = TestSupport.date(2026, 12, 10, 12, calendar: cal)
        XCTAssertNil(MoodStability.compute(series([3, 3, 3], now: now), now: now, calendar: cal))
    }

    func testSteadyMood() throws {
        let now = TestSupport.date(2026, 12, 10, 12, calendar: cal)
        let s = try XCTUnwrap(MoodStability.compute(series([4, 4, 4, 4, 4], now: now), now: now, calendar: cal))
        XCTAssertEqual(s.mssd, 0)
        XCTAssertEqual(s.score, 100)
        XCTAssertEqual(s.level, .stable)
    }

    func testAlternatingSwingsAreVolatile() throws {
        let now = TestSupport.date(2026, 12, 10, 12, calendar: cal)
        let s = try XCTUnwrap(MoodStability.compute(series([1, 5, 1, 5, 1], now: now), now: now, calendar: cal))
        XCTAssertEqual(s.mssd, 16)
        XCTAssertEqual(s.score, 0)
        XCTAssertEqual(s.level, .volatile)
    }

    func testModerateSwings() throws {
        let now = TestSupport.date(2026, 12, 10, 12, calendar: cal)
        // successive diffs 1, -1, 1, -1 → MSSD 1 → score 75
        let s = try XCTUnwrap(MoodStability.compute(series([3, 4, 3, 4, 3], now: now), now: now, calendar: cal))
        XCTAssertEqual(s.mssd, 1, accuracy: 1e-9)
        XCTAssertEqual(s.score, 75)
        XCTAssertEqual(s.level, .stable)
        XCTAssertEqual(s.days, 5)
    }
}

final class PlaylistTests: XCTestCase {
    let library = TestSupport.library
    let cal = TestSupport.calendar()

    func testMorningStartsWithTodaysAffirmation() {
        let date = TestSupport.date(2026, 12, 8, 7, calendar: cal)
        let p = AffirmationPlaylist.make(.morning, count: 8, library: library, date: date, calendar: cal)
        XCTAssertEqual(p.items.first?.kind, .intro)
        XCTAssertEqual(p.items.last?.kind, .closing)
        XCTAssertEqual(p.items[1].affirmationID, library.dailyAffirmation(for: date, calendar: cal).id)
        let ids = p.items.filter { $0.kind == .affirmation }.compactMap(\.affirmationID)
        XCTAssertEqual(ids.count, 8)
        XCTAssertEqual(Set(ids).count, 8, "no repeats")
        XCTAssertEqual(Set(p.items.map(\.id)).count, p.items.count)
    }

    func testEveryPlaylistIsWellFormed() {
        for kind in AffirmationPlaylist.Kind.allCases {
            let p = AffirmationPlaylist.make(kind, library: library, date: Date(), calendar: cal)
            XCTAssertGreaterThan(p.estimatedDuration, 60, "\(kind)")
            for item in p.items {
                XCTAssertFalse(item.text.isEmpty)
                XCTAssertFalse(item.text.contains("LORD"), "spoken as Lord")
                if let id = item.affirmationID {
                    let a = library.affirmation(id: id)!
                    XCTAssertTrue(kind.themes.contains(a.theme) || kind == .morning, "\(kind) \(id)")
                }
            }
        }
    }

    func testRotatesDaily() {
        let d1 = TestSupport.date(2026, 12, 8, 7, calendar: cal)
        let d2 = cal.date(byAdding: .day, value: 1, to: d1)!
        let a = AffirmationPlaylist.make(.peace, library: library, date: d1, calendar: cal).items.map(\.id)
        let b = AffirmationPlaylist.make(.peace, library: library, date: d2, calendar: cal).items.map(\.id)
        XCTAssertNotEqual(a, b)
    }

    func testWithoutVerses() {
        let p = AffirmationPlaylist.make(.identity, count: 5, includeVerses: false, library: library, date: Date(), calendar: cal)
        XCTAssertFalse(p.items.contains { $0.kind == .verse })
        XCTAssertEqual(p.items.count, 7)
    }

    func testSpokenReference() {
        XCTAssertEqual(AffirmationPlaylist.spokenReference("Romans 12:2"), "Romans 12, verse 2")
        XCTAssertEqual(AffirmationPlaylist.spokenReference("Lamentations 3:22–23"), "Lamentations 3, verses 22 to 23")
    }
}

final class CharacterGuideTests: XCTestCase {
    func testSectionsAreCompleteAndLinked() {
        XCTAssertEqual(CharacterGuide.sections.map(\.id), ["highly-sensitive", "high-character", "radiant-presence"])
        for s in CharacterGuide.sections {
            XCTAssertGreaterThanOrEqual(s.characteristics.count, 4, s.id)
            XCTAssertGreaterThanOrEqual(s.healthyHabits.count, 5, s.id)
            XCTAssertGreaterThanOrEqual(s.lifestyle.count, 4, s.id)
            XCTAssertFalse(s.watchOutFor.isEmpty)
            XCTAssertFalse(s.inChrist.isEmpty)
            for id in s.affirmationIDs { XCTAssertNotNil(TestSupport.library.affirmation(id: id), "\(s.id) → \(id)") }
            for id in s.citations { XCTAssertNotNil(TestSupport.library.citation(id: id), "\(s.id) → \(id)") }
        }
        XCTAssertGreaterThanOrEqual(CharacterGuide.synthesis.count, 4)
    }

    func testAuraSectionIsHonestAboutEvidence() {
        let s = CharacterGuide.radiantPresence
        XCTAssertTrue(s.overview.contains("no scientific evidence"))
        XCTAssertTrue(s.evidenceNote.contains("not supported by evidence"))
    }
}
