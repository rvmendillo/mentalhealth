import Foundation

/// A transparent daily energy estimate (0–100), inspired by wearable "body battery" ideas:
/// sleep recharges, stress drains, restorative practices help you recover.
///
/// Wearables such as Garmin estimate this from heart-rate variability measured all day
/// (HRV is a well-studied stress marker; Beauchaine & Thayer, 2015). Renewed Mind has no sensor,
/// so it estimates from what you report and do. It is a reflection aid, not a medical measurement.
public struct EnergyReading: Equatable, Sendable {
    public struct Contributor: Equatable, Sendable, Identifiable {
        public let label: String
        public let points: Int
        public var id: String { label }
    }

    public enum Level: String, Sendable {
        case high, moderate, low, depleted

        public var title: String {
            switch self {
            case .high: return "High energy"
            case .moderate: return "Moderate energy"
            case .low: return "Low energy"
            case .depleted: return "Running on empty"
            }
        }

        public var guidance: String {
            switch self {
            case .high: return "A good day to serve, create, or tackle something meaningful. Keep some margin."
            case .moderate: return "Pace yourself: plan a pause between demanding tasks."
            case .low: return "Protect your energy today. Choose rest, gentle movement, and one small step."
            case .depleted: return "Your reserves look low. Rest is not failure. “Come to Me… and I will give you rest.”"
            }
        }

        static func from(score: Int) -> Level {
            if score >= 70 { return .high }
            if score >= 40 { return .moderate }
            if score >= 20 { return .low }
            return .depleted
        }
    }

    public let day: Date
    public let score: Int
    public let level: Level
    public let contributors: [Contributor]
    /// True when no sleep or energy rating was given, so the estimate rests on defaults.
    public let isEstimate: Bool
}

public enum EnergyModel {
    public static let baseline = 25
    static let restorativeDimensions: Set<WellnessDimension> = [.spiritual, .emotional]

    /// Energy for the calendar day containing `day`, from that day's check-ins and practices.
    public static func reading(for day: Date, data: AppData, library: ContentLibrary,
                               calendar: Calendar = .current) -> EnergyReading {
        let start = calendar.startOfDay(for: day)
        let checkIns = data.checkIns.filter { calendar.isDate($0.date, inSameDayAs: start) }
        let sessions = data.sessions.filter { calendar.isDate($0.date, inSameDayAs: start) }
        var contributors: [EnergyReading.Contributor] = [.init(label: "Baseline", points: baseline)]

        // Overnight recharge from sleep: up to +45 for 7–9 hours (Watson et al., 2015).
        let sleep = checkIns.compactMap(\.sleepHours).last
        let poorSleepTag = checkIns.contains { $0.factors.contains(.poorSleep) }
        let restedTag = checkIns.contains { $0.factors.contains(.rested) }
        let sleepPoints: Int
        if let sleep {
            sleepPoints = sleepRecharge(hours: sleep)
            contributors.append(.init(label: String(format: "Sleep (%.1f h)", sleep), points: sleepPoints))
        } else if poorSleepTag {
            sleepPoints = 12
            contributors.append(.init(label: "Sleep (poor)", points: sleepPoints))
        } else if restedTag {
            sleepPoints = 40
            contributors.append(.init(label: "Sleep (rested)", points: sleepPoints))
        } else {
            sleepPoints = 28
            contributors.append(.init(label: "Sleep (not logged)", points: sleepPoints))
        }

        // How you feel: self-rated energy is the strongest signal (−20 … +20).
        let energies = checkIns.compactMap(\.energy)
        if !energies.isEmpty {
            let mean = Double(energies.reduce(0, +)) / Double(energies.count)
            contributors.append(.init(label: "How energetic you feel", points: Int(((mean - 3) * 10).rounded())))
        } else if checkIns.contains(where: { $0.factors.contains(.lowEnergy) }) {
            contributors.append(.init(label: "Low energy noted", points: -10))
        }

        // Mood (−8 … +8).
        if !checkIns.isEmpty {
            let mood = Double(checkIns.map(\.mood).reduce(0, +)) / Double(checkIns.count)
            let points = Int(((mood - 3) * 4).rounded())
            if points != 0 { contributors.append(.init(label: "Mood", points: points)) }
        }

        // Stress drains (0 … −24).
        let stresses = checkIns.compactMap(\.stress)
        if !stresses.isEmpty {
            let mean = Double(stresses.reduce(0, +)) / Double(stresses.count)
            let points = -Int(((mean - 1) * 6).rounded())
            if points != 0 { contributors.append(.init(label: "Stress", points: points)) }
        } else {
            let tags = checkIns.flatMap(\.factors).filter { [.stressed, .anxious, .overwhelmed, .conflict].contains($0) }
            let distinct = Set(tags).count
            if distinct > 0 { contributors.append(.init(label: "Stress noted", points: -6 * min(distinct, 3))) }
        }

        // Recovery from restorative practices (+4 each, up to +12) and time outdoors/connection (+3 each).
        let restorative = sessions.filter { s in
            guard let p = library.practice(id: s.practiceID) else { return false }
            return restorativeDimensions.contains(p.dimension) || p.kind == .breathing || p.id == "sleep-wind-down" || p.id == "sabbath-pause"
        }.count
        if restorative > 0 { contributors.append(.init(label: "Restorative practices", points: min(12, restorative * 4))) }
        let lifts = Set(checkIns.flatMap(\.factors)).intersection([.outdoors, .connected, .prayed]).count
        if lifts > 0 { contributors.append(.init(label: "Prayer, people, or outdoors", points: 3 * lifts)) }

        let raw = contributors.reduce(0) { $0 + $1.points }
        let score = min(100, max(0, raw))
        return EnergyReading(day: start, score: score, level: .from(score: score), contributors: contributors,
                             isEstimate: sleep == nil && energies.isEmpty)
    }

    /// Sleep recharge in points: rises to +45 at 7–9 hours, tapers below and slightly above.
    public static func sleepRecharge(hours: Double) -> Int {
        let h = max(0, hours)
        let value: Double
        switch h {
        case ..<7: value = 45 * (h / 7)
        case ...9: value = 45
        default: value = max(30, 45 - (h - 9) * 5)
        }
        return Int(value.rounded())
    }

    /// Readings for the last `days` days that have any check-in, oldest first.
    public static func history(days: Int, data: AppData, library: ContentLibrary, now: Date = Date(),
                               calendar: Calendar = .current) -> [EnergyReading] {
        let today = calendar.startOfDay(for: now)
        return (0..<max(0, days)).reversed().compactMap { offset -> EnergyReading? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  data.checkIns.contains(where: { calendar.isDate($0.date, inSameDayAs: day) }) else { return nil }
            return reading(for: day, data: data, library: library, calendar: calendar)
        }
    }
}

/// How steady mood has been, from day-to-day changes (mean squared successive difference, MSSD;
/// Jahng, Wood & Trull, 2008). Large swings between consecutive days lower stability.
public struct MoodStability: Equatable, Sendable {
    public enum Level: String, Sendable {
        case stable, variable, volatile

        public var title: String {
            switch self {
            case .stable: return "Steady"
            case .variable: return "Some ups and downs"
            case .volatile: return "Big swings"
            }
        }

        public var guidance: String {
            switch self {
            case .stable: return "Your mood has been fairly steady. Keep the rhythms that anchor you."
            case .variable: return "Some ups and downs are normal. Notice what tends to come before the dips."
            case .volatile: return "Your mood has swung a lot lately. Regular sleep, routines, and talking with someone you trust can help. If swings feel extreme, please talk with a doctor."
            }
        }
    }

    public let score: Int
    public let level: Level
    public let mssd: Double
    public let averageMood: Double
    public let days: Int

    public static let minimumDays = 4

    /// Uses daily mean mood over the last `window` days. Returns nil with fewer than 4 days of data.
    public static func compute(_ checkIns: [CheckIn], window: Int = 14, now: Date = Date(),
                               calendar: Calendar = .current) -> MoodStability? {
        let daily = MoodAnalytics.dailyAverages(checkIns, days: window, now: now, calendar: calendar)
        guard daily.count >= minimumDays else { return nil }
        var sum = 0.0
        for i in 1..<daily.count {
            let d = daily[i].average - daily[i - 1].average
            sum += d * d
        }
        let mssd = sum / Double(daily.count - 1)
        // MSSD on a 1–5 scale ranges 0…16; 4 (a 2-point swing every day) maps to 0.
        let score = Int(max(0, min(100, (1 - mssd / 4) * 100)).rounded())
        let level: Level = score >= 75 ? .stable : (score >= 50 ? .variable : .volatile)
        let mean = daily.map(\.average).reduce(0, +) / Double(daily.count)
        return MoodStability(score: score, level: level, mssd: mssd, averageMood: mean, days: daily.count)
    }
}
