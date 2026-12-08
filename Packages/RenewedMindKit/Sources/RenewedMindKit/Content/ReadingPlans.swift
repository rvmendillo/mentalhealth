import Foundation

/// Short, practical readings on building Christ-centered habits, one plan per kind of person.
public struct Reading: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let bigIdea: String
    public let body: [String]
    /// Exact Berean Standard Bible text (verified by Tools/validate_content.py).
    public let reference: String
    public let verse: String
    public let science: String
    public let citations: [String]
    /// The two-minute version of the habit.
    public let tinyHabit: String
    /// "After I ___, I will ___."
    public let habitStack: String
    /// How to change the environment so the habit is easier.
    public let makeItEasy: String
    public let reflection: String
}

public struct ReadingPlan: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    /// The character-guide portrait this plan belongs to, or nil for the general plan.
    public let guideSectionID: String?
    public let title: String
    public let subtitle: String
    public let symbol: String
    public let readings: [Reading]
}

public enum ReadingPlans {
    public static let all: [ReadingPlan] = {
        do {
            return try load(from: .module)
        } catch {
            fatalError("RenewedMindKit readings failed to load: \(error)")
        }
    }()

    public static func load(from bundle: Bundle) throws -> [ReadingPlan] {
        guard let url = bundle.url(forResource: "readings", withExtension: "json") else {
            throw ContentError.missingResource("readings.json")
        }
        return try JSONDecoder().decode([ReadingPlan].self, from: Data(contentsOf: url))
    }

    public static func plan(id: String) -> ReadingPlan? { all.first { $0.id == id } }

    public static func plan(forGuideSection id: String) -> ReadingPlan? { all.first { $0.guideSectionID == id } }

    /// The first reading in the plan that hasn't been completed, or nil when the plan is finished.
    public static func nextReading(in plan: ReadingPlan, completed: Set<String>) -> Reading? {
        plan.readings.first { !completed.contains($0.id) }
    }

    public static func progress(of plan: ReadingPlan, completed: Set<String>) -> Double {
        guard !plan.readings.isEmpty else { return 0 }
        return Double(plan.readings.filter { completed.contains($0.id) }.count) / Double(plan.readings.count)
    }
}
