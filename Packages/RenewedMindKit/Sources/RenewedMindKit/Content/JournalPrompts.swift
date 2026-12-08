import Foundation

/// Reflective writing prompts for the free journal, grouped by intention.
public struct JournalPrompt: Equatable, Sendable, Identifiable {
    public enum Category: String, CaseIterable, Sendable, Identifiable {
        case gratitude, lament, identity, hope, relationships, rest

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .gratitude: return "Gratitude"
            case .lament: return "Honest lament"
            case .identity: return "Identity in Christ"
            case .hope: return "Hope ahead"
            case .relationships: return "People"
            case .rest: return "Rest"
            }
        }

        public var symbol: String {
            switch self {
            case .gratitude: return "gift"
            case .lament: return "cloud.rain"
            case .identity: return "person.crop.circle.badge.checkmark"
            case .hope: return "sunrise"
            case .relationships: return "person.2"
            case .rest: return "moon.stars"
            }
        }
    }

    public let id: String
    public let category: Category
    public let text: String
}

public enum JournalPrompts {
    public static let all: [JournalPrompt] = {
        let raw: [(JournalPrompt.Category, [String])] = [
            (.gratitude, [
                "What are three good things from today, and what part did you play in them?",
                "Who is someone you're thankful for? What would you want them to know?",
                "Where did you notice Almighty God's kindness in an ordinary moment this week?",
                "What is something small you usually overlook that made life a little easier today?",
            ]),
            (.lament, [
                "What is weighing on you right now? Tell Almighty God honestly, as the psalmists did.",
                "What feels unfair or unresolved? Write it down without tidying it up.",
                "What are you grieving, even if it seems small to others?",
                "After naming what hurts, what is one thing you still trust about Almighty God?",
            ]),
            (.identity, [
                "What lie have you been believing about yourself? What is truer in Christ?",
                "Where do you tend to look for your worth? What would it be like to receive it as a gift?",
                "What gifts has Almighty God given you that you could use for someone this week?",
                "How would someone who loves you describe you? Can you believe them a little more?",
            ]),
            (.hope, [
                "Imagine a year from now when things have gone well. What does a good day look like?",
                "What is one small step toward something that matters to you?",
                "When have you come through something hard before? What helped?",
                "What are you looking forward to, even something tiny?",
            ]),
            (.relationships, [
                "Who would you like to reconnect with? What is a simple way to reach out?",
                "Is there someone you need to forgive, or ask forgiveness from? What is one honest step?",
                "Who has encouraged you lately? How could you encourage someone else?",
            ]),
            (.rest, [
                "What can you set down tonight and entrust to Almighty God until morning?",
                "What drained you today, and what restored you?",
                "Where could you build a little more quiet margin into tomorrow?",
            ]),
        ]
        return raw.flatMap { category, texts in
            texts.enumerated().map { JournalPrompt(id: "\(category.rawValue)-\($0.offset + 1)", category: category, text: $0.element) }
        }
    }()

    public static func prompts(in category: JournalPrompt.Category) -> [JournalPrompt] {
        all.filter { $0.category == category }
    }

    /// A different prompt each day, stable within the day.
    public static func daily(for date: Date = Date(), calendar: Calendar = .current) -> JournalPrompt {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return all[(day * 7 + 3) % all.count]
    }

    /// A prompt suited to the person's mood: lament when low, gratitude when high.
    public static func suggested(forMood mood: Int?, date: Date = Date(), calendar: Calendar = .current) -> JournalPrompt {
        guard let mood else { return daily(for: date, calendar: calendar) }
        let category: JournalPrompt.Category = mood <= 2 ? .lament : (mood >= 4 ? .gratitude : .hope)
        let options = prompts(in: category)
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return options[day % options.count]
    }
}
