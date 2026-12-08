import Foundation

/// Gentle milestones that celebrate consistency. Badges are never taken away, and missing a day is never punished.
public enum Badge: String, CaseIterable, Codable, Sendable, Identifiable {
    case firstStep, threeDayStreak, weekStreak, monthStreak
    case firstReframe, renewedMind
    case firstPractice, explorer, practiceRhythm
    case gratefulHeart, journaler
    case firstConversation
    case selfAware, wellbeingCheck

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .firstStep: return "First step"
        case .threeDayStreak: return "Three days"
        case .weekStreak: return "A full week"
        case .monthStreak: return "Thirty days"
        case .firstReframe: return "Renewed thought"
        case .renewedMind: return "Renewed mind"
        case .firstPractice: return "First practice"
        case .explorer: return "Explorer"
        case .practiceRhythm: return "Rhythm of grace"
        case .gratefulHeart: return "Grateful heart"
        case .journaler: return "Faithful journaler"
        case .firstConversation: return "Opened up"
        case .selfAware: return "Self-aware"
        case .wellbeingCheck: return "Well-being check"
        }
    }

    public var detail: String {
        switch self {
        case .firstStep: return "Checked in for the first time."
        case .threeDayStreak: return "Showed up three days in a row."
        case .weekStreak: return "Showed up seven days in a row."
        case .monthStreak: return "Showed up thirty days in a row."
        case .firstReframe: return "Renewed your first thought."
        case .renewedMind: return "Renewed ten thoughts."
        case .firstPractice: return "Completed your first practice."
        case .explorer: return "Tried five different practices."
        case .practiceRhythm: return "Completed twenty practices."
        case .gratefulHeart: return "Wrote three gratitude entries."
        case .journaler: return "Wrote ten journal entries."
        case .firstConversation: return "Talked with your companion."
        case .selfAware: return "Logged ten check-ins."
        case .wellbeingCheck: return "Completed the WHO-5 well-being check."
        }
    }

    public var symbol: String {
        switch self {
        case .firstStep: return "figure.walk"
        case .threeDayStreak: return "flame"
        case .weekStreak: return "flame.fill"
        case .monthStreak: return "crown"
        case .firstReframe: return "arrow.triangle.2.circlepath"
        case .renewedMind: return "brain.head.profile"
        case .firstPractice: return "leaf"
        case .explorer: return "map"
        case .practiceRhythm: return "metronome"
        case .gratefulHeart: return "heart.text.square"
        case .journaler: return "book"
        case .firstConversation: return "bubble.left.and.bubble.right"
        case .selfAware: return "eye"
        case .wellbeingCheck: return "checklist"
        }
    }

    /// The verse-anchored encouragement shown when a badge is earned.
    public var encouragement: String {
        switch self {
        case .threeDayStreak, .weekStreak, .monthStreak, .practiceRhythm:
            return "With Almighty God's strength, I will not grow weary in doing good."
        default:
            return "Almighty God will carry on to completion the good work He began in me."
        }
    }
}

public struct BadgeProgress: Equatable, Sendable, Identifiable {
    public let badge: Badge
    public let current: Int
    public let target: Int
    public var id: String { badge.id }
    public var isEarned: Bool { current >= target }
    public var fraction: Double { target == 0 ? 1 : min(1, Double(current) / Double(target)) }
}

public enum Achievements {
    static let gratitudePractices: Set<String> = ["three-good-things", "gratitude-letter"]

    /// Progress toward every badge, in display order.
    public static func progress(data: AppData, now: Date = Date(), calendar: Calendar = .current) -> [BadgeProgress] {
        let best = longestStreak(activityDates: data.activityDates, now: now, calendar: calendar)
        let completedPractices = data.sessions.filter { $0.date <= now }
        let distinct = Set(completedPractices.map(\.practiceID)).count
        let gratitude = data.journal.filter { gratitudePractices.contains($0.practiceID) && !$0.isEmpty }.count
            + data.sessions.filter { gratitudePractices.contains($0.practiceID) }.count
        let journalCount = data.journal.filter { !$0.isEmpty }.count
        let spoke = data.chat.contains { $0.role == .user } ? 1 : 0
        func p(_ badge: Badge, _ current: Int, _ target: Int) -> BadgeProgress {
            BadgeProgress(badge: badge, current: current, target: target)
        }
        return [
            p(.firstStep, data.checkIns.count, 1),
            p(.threeDayStreak, best, 3),
            p(.weekStreak, best, 7),
            p(.monthStreak, best, 30),
            p(.firstReframe, data.reframes.count, 1),
            p(.renewedMind, data.reframes.count, 10),
            p(.firstPractice, completedPractices.count, 1),
            p(.explorer, distinct, 5),
            p(.practiceRhythm, completedPractices.count, 20),
            p(.gratefulHeart, gratitude, 3),
            p(.journaler, journalCount, 10),
            p(.firstConversation, spoke, 1),
            p(.selfAware, data.checkIns.count, 10),
            p(.wellbeingCheck, data.wellbeing.count, 1),
        ]
    }

    public static func earned(data: AppData, now: Date = Date(), calendar: Calendar = .current) -> [Badge] {
        progress(data: data, now: now, calendar: calendar).filter(\.isEarned).map(\.badge)
    }

    /// Badges earned by `after` that were not earned by `before` (used to celebrate new ones).
    public static func newlyEarned(before: AppData, after: AppData, now: Date = Date()) -> [Badge] {
        let old = Set(earned(data: before, now: now))
        return earned(data: after, now: now).filter { !old.contains($0) }
    }

    /// The longest run of consecutive active days.
    public static func longestStreak(activityDates: [Date], now: Date = Date(), calendar: Calendar = .current) -> Int {
        let days = Set(activityDates.filter { $0 <= now }.map { calendar.startOfDay(for: $0) }).sorted()
        var best = 0
        var run = 0
        var previous: Date?
        for day in days {
            if let previous, let next = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(next, inSameDayAs: day) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }
}
