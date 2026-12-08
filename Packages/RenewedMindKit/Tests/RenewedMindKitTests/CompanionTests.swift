import XCTest
@testable import RenewedMindKit
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private struct StubResponder: CompanionResponder {
    var reply: CompanionReply?
    var source: ReframeSource { .claude }
    func respond(history: [ChatMessage], library: ContentLibrary) async throws -> CompanionReply {
        guard let reply else { throw ClaudeError.overloaded }
        return reply
    }
}

private final class SpyResponder: CompanionResponder, @unchecked Sendable {
    var calls = 0
    var source: ReframeSource { .claude }
    func respond(history: [ChatMessage], library: ContentLibrary) async throws -> CompanionReply {
        calls += 1
        return CompanionReply(text: "AI reply")
    }
}

final class CompanionTests: XCTestCase {
    let library = TestSupport.library
    lazy var coordinator = CompanionCoordinator(library: library)

    func user(_ text: String) -> ChatMessage { ChatMessage(role: .user, text: text) }

    func testCrisisMessageNeverReachesAI() async {
        let spy = SpyResponder()
        let reply = await coordinator.reply(history: [user("I want to kill myself")], ai: spy)
        XCTAssertEqual(spy.calls, 0)
        XCTAssertTrue(reply.showsCrisisResources)
        XCTAssertEqual(reply.role, .companion)
    }

    func testAIReplyUsedAndInvalidIDsDropped() async {
        let stub = StubResponder(reply: CompanionReply(text: "I hear you.", affirmationID: "peace-isaiah-26-3", practiceID: "breath-prayer"))
        let reply = await coordinator.reply(history: [user("Work has been stressful")], ai: stub)
        XCTAssertEqual(reply.text, "I hear you.")
        XCTAssertEqual(reply.source, .claude)
        XCTAssertEqual(reply.affirmationID, "peace-isaiah-26-3")
    }

    func testFallsBackOfflineOnAIError() async {
        let reply = await coordinator.reply(history: [user("I always mess everything up")], ai: StubResponder(reply: nil))
        XCTAssertEqual(reply.source, .offline)
        XCTAssertFalse(reply.text.isEmpty)
        XCTAssertTrue(reply.text.contains("?"), "offline reply asks a question: \(reply.text)")
    }

    func testOfflineGreetingAndGratitude() async {
        let hello = await coordinator.reply(history: [user("hi")], ai: nil)
        XCTAssertTrue(hello.text.contains("Hello"))
        let thanks = await coordinator.reply(history: [user("I'm feeling grateful today")], ai: nil)
        XCTAssertTrue(thanks.text.contains("savor"))
    }

    func testApiMessagesAlternateAndEndWithUser() {
        let history = [
            ChatMessage(role: .companion, text: CompanionCoordinator.greeting),
            user("one"), user("two"),
            ChatMessage(role: .companion, text: "reply"),
            user("three"),
            ChatMessage(role: .companion, text: "pending"),
        ]
        let messages = CompanionPrompt.apiMessages(history)
        XCTAssertEqual(messages.map { $0["role"]! }, ["user", "assistant", "user"])
        XCTAssertEqual(messages[0]["content"], "one\n\ntwo")
    }

    func testParseValidatesIDs() throws {
        let json = #"{"reply":"Hi","affirmation_id":"nope","practice_id":"breath-prayer","safety_concern":false}"#
        let reply = try CompanionPrompt.parse(json, library: library)
        XCTAssertNil(reply.affirmationID)
        XCTAssertEqual(reply.practiceID, "breath-prayer")
        XCTAssertThrowsError(try CompanionPrompt.parse("not json", library: library))
    }

    func testSchemaAndPromptMentionNaming() throws {
        let schema = CompanionPrompt.responseSchema(library: library)
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: schema))
        XCTAssertTrue(CompanionPrompt.systemPrompt(library: library).contains("Almighty God"))
    }

    func testClaudeCompanionSendsMultiTurnBody() async throws {
        let transport = MockTransport([
            .http(200, #"{"model":"claude-fable-5-2","stop_reason":"end_turn","content":[{"type":"text","text":"{\"reply\":\"Peace to you.\",\"affirmation_id\":null,\"practice_id\":null,\"safety_concern\":false}"}]}"#, [:]),
        ])
        let companion = ClaudeCompanion(client: ClaudeClient(apiKey: "k", transport: transport, sleeper: { _ in }), model: .fable52)
        let reply = try await companion.respond(history: [user("hello"), ChatMessage(role: .companion, text: "Hi"), user("tired")], library: library)
        XCTAssertEqual(reply.text, "Peace to you.")
        XCTAssertEqual(reply.modelID, "claude-fable-5-2")
        let body = transport.body(at: 0)
        let messages = try XCTUnwrap(body["messages"] as? [[String: String]])
        XCTAssertEqual(messages.count, 3)
        XCTAssertEqual(messages.last?["content"], "tired")
    }

    func testChatDecodesFromOlderData() throws {
        let data = AppData()
        let encoded = try JSONEncoder().encode(data)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "chat")
        let decoded = try JSONDecoder().decode(AppData.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(decoded.chat, [])
    }
}

final class AchievementTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    func day(_ offset: Int, from now: Date) -> Date { cal.date(byAdding: .day, value: -offset, to: now)! }

    func testLongestStreakFindsBestRun() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let dates = [0, 1, 2, 5, 6, 7, 8, 9, 20].map { day($0, from: now) } + [day(1, from: now)]
        XCTAssertEqual(Achievements.longestStreak(activityDates: dates, now: now, calendar: cal), 5)
        XCTAssertEqual(Achievements.longestStreak(activityDates: [], now: now, calendar: cal), 0)
    }

    func testBadgesEarnedFromData() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var data = AppData()
        XCTAssertTrue(Achievements.earned(data: data, now: now, calendar: cal).isEmpty)
        for offset in 0..<7 { data.checkIns.append(CheckIn(date: day(offset, from: now), mood: 3)) }
        data.chat.append(ChatMessage(date: now, role: .user, text: "hi"))
        let earned = Set(Achievements.earned(data: data, now: now, calendar: cal))
        XCTAssertTrue(earned.isSuperset(of: [.firstStep, .threeDayStreak, .weekStreak, .firstConversation]))
        XCTAssertFalse(earned.contains(.monthStreak))
        let before = data
        data.reframes.append(ReframeEntry(date: now, thought: "x", result: ReframeEngine(library: TestSupport.library).reframe("I failed")))
        XCTAssertEqual(Achievements.newlyEarned(before: before, after: data, now: now), [.firstReframe])
    }

    func testEveryBadgeHasCopy() {
        for badge in Badge.allCases {
            XCTAssertFalse(badge.title.isEmpty)
            XCTAssertFalse(badge.detail.isEmpty)
            XCTAssertTrue(badge.encouragement.contains("Almighty God"))
        }
        XCTAssertEqual(Achievements.progress(data: AppData()).count, Badge.allCases.count)
    }
}

final class JournalPromptTests: XCTestCase {
    func testPromptsUniqueAndDailyStable() {
        XCTAssertEqual(Set(JournalPrompts.all.map(\.id)).count, JournalPrompts.all.count)
        for category in JournalPrompt.Category.allCases { XCTAssertFalse(JournalPrompts.prompts(in: category).isEmpty) }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let morning = Date(timeIntervalSince1970: 1_800_000_000)
        let later = morning.addingTimeInterval(3600)
        XCTAssertEqual(JournalPrompts.daily(for: morning, calendar: cal), JournalPrompts.daily(for: later, calendar: cal))
    }

    func testMoodSuggestsFittingCategory() {
        XCTAssertEqual(JournalPrompts.suggested(forMood: 1).category, .lament)
        XCTAssertEqual(JournalPrompts.suggested(forMood: 5).category, .gratitude)
        XCTAssertEqual(JournalPrompts.suggested(forMood: 3).category, .hope)
    }

    func testFreeJournalEntryClampsMood() {
        let entry = JournalEntry(practiceID: JournalEntry.freeJournalID, responses: ["hi"], mood: 9, prompt: "p")
        XCTAssertEqual(entry.mood, 5)
        XCTAssertTrue(entry.isFreeJournal)
    }
}

final class ScriptureFieldsTests: XCTestCase {
    func testFieldsLoadAndAreComplete() throws {
        let content = ScriptureFields.shared
        XCTAssertGreaterThanOrEqual(content.fields.count, 25)
        XCTAssertEqual(Set(content.fields.map(\.id)).count, content.fields.count)
        for field in content.fields {
            for text in [field.title, field.reference, field.verse, field.connection, field.analysis, field.practice, field.limits] {
                XCTAssertFalse(text.trimmingCharacters(in: .whitespaces).isEmpty, field.id)
            }
        }
        let groups = content.groups.map(\.name)
        XCTAssertTrue(groups.contains("Natural sciences"))
        XCTAssertTrue(groups.contains("Formal sciences"))
        XCTAssertEqual(content.groups.flatMap(\.fields).count, content.fields.count)
    }

    func testOneOverXMeditation() throws {
        let meditation = try XCTUnwrap(ScriptureFields.shared.meditations.first { $0.id == "limit-of-one-over-x" })
        XCTAssertEqual(meditation.reference, "John 3:30")
        XCTAssertEqual(meditation.verse, "He must increase; I must decrease.")
        XCTAssertTrue(meditation.honestNote.contains("isn't a mathematical proof"))
    }

    func testOurWordingAvoidsBareLord() {
        for field in ScriptureFields.shared.fields {
            for text in [field.analysis, field.practice, field.limits] {
                XCTAssertFalse(text.contains(" the Lord") || text.contains(" the LORD"), "\(field.id): \(text)")
            }
        }
    }
}

final class FieldsPrincipleTests: XCTestCase {
    func testOneTruthPrincipleLeads() {
        let first = ScriptureFields.shared.principles.first
        XCTAssertEqual(first?.title, "One truth, one source")
        XCTAssertTrue(first?.detail.contains("I am the way and the truth and the life") == true)
    }
}

final class ReadingPlanTests: XCTestCase {
    func testPlansLoadAndLinkToGuide() {
        let plans = ReadingPlans.all
        XCTAssertEqual(plans.count, 4)
        for section in CharacterGuide.sections {
            XCTAssertNotNil(ReadingPlans.plan(forGuideSection: section.id), section.id)
        }
        let ids = plans.flatMap(\.readings).map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testEveryReadingIsComplete() {
        let library = TestSupport.library
        for reading in ReadingPlans.all.flatMap(\.readings) {
            XCTAssertGreaterThanOrEqual(reading.body.count, 2, reading.id)
            for text in [reading.bigIdea, reading.verse, reading.tinyHabit, reading.makeItEasy, reading.reflection, reading.science] {
                XCTAssertFalse(text.isEmpty, reading.id)
            }
            XCTAssertTrue(reading.habitStack.hasPrefix("After I") || reading.habitStack.hasPrefix("When I")
                          || reading.habitStack.hasPrefix("Before I") || reading.habitStack.hasPrefix("After someone"), reading.id)
            for id in reading.citations { XCTAssertNotNil(library.citation(id: id), "\(reading.id): \(id)") }
        }
    }

    func testProgressAndNextReading() throws {
        let plan = try XCTUnwrap(ReadingPlans.plan(id: "habits-of-grace"))
        XCTAssertEqual(ReadingPlans.nextReading(in: plan, completed: [])?.id, plan.readings[0].id)
        let done = Set(plan.readings.prefix(2).map(\.id))
        XCTAssertEqual(ReadingPlans.nextReading(in: plan, completed: done)?.id, plan.readings[2].id)
        XCTAssertEqual(ReadingPlans.progress(of: plan, completed: done), 2.0 / Double(plan.readings.count), accuracy: 0.001)
        XCTAssertNil(ReadingPlans.nextReading(in: plan, completed: Set(plan.readings.map(\.id))))
    }
}
