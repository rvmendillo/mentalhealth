import Foundation

/// A Daylio-style analysis of imported Daylio check-ins. Pure and testable; the app only draws it.
public struct DaylioReport: Equatable, Sendable {
    public struct MonthValue: Equatable, Sendable, Identifiable {
        /// First day of the month.
        public let month: Date
        public let value: Double
        public let days: Int
        public var id: Date { month }
    }

    public struct YearPixels: Equatable, Sendable, Identifiable {
        public let year: Int
        /// Start of day → that day's average mood. Days without entries are absent.
        public let days: [Date: Double]
        public var id: Int { year }
    }

    public struct Stability: Equatable, Sendable {
        public let score: Int
        public let mssd: Double
        public let days: Int
    }

    public struct WeekdayMood: Equatable, Sendable, Identifiable {
        /// Calendar weekday, 1 = Sunday … 7 = Saturday.
        public let weekday: Int
        public let name: String
        public let average: Double?
        public let count: Int
        public var id: Int { weekday }
    }

    public enum TimeOfDay: String, CaseIterable, Sendable {
        case morning, afternoon, evening, night

        public var title: String { rawValue.capitalized }
        public var hours: String {
            switch self {
            case .morning: return "5–11"
            case .afternoon: return "12–16"
            case .evening: return "17–21"
            case .night: return "22–4"
            }
        }

        public static func of(hour: Int) -> TimeOfDay {
            switch hour {
            case 5...11: return .morning
            case 12...16: return .afternoon
            case 17...21: return .evening
            default: return .night
            }
        }
    }

    public struct TimeOfDayMood: Equatable, Sendable, Identifiable {
        public let part: TimeOfDay
        public let average: Double?
        public let count: Int
        public var id: String { part.rawValue }
    }

    public struct ActivityImpact: Equatable, Sendable, Identifiable {
        public let name: String
        public let count: Int
        public let withAverage: Double
        /// Average mood of entries without the activity; nil when every entry has it.
        public let withoutAverage: Double?
        public var id: String { name }
        public var difference: Double? { withoutAverage.map { withAverage - $0 } }
    }

    /// Activities need this many uses to be listed.
    public static let minimumActivityUses = 3

    public let entryCount: Int
    public let daysLogged: Int
    public let firstDate: Date
    public let lastDate: Date
    public let averageMood: Double
    /// Longest run of consecutive logged days, computed from the entries.
    public let longestRun: Int
    /// Daylio's own longest chain, when the backup records it.
    public let daylioLongestChain: Int?
    public let monthlyMood: [MonthValue]
    /// Entries per mood; index 0 is mood 1 (worst) … index 4 is mood 5 (best).
    public let moodCounts: [Int]
    public let yearPixels: [YearPixels]
    public let stability: Stability?
    public let monthlyStability: [MonthValue]
    public let weekdays: [WeekdayMood]
    public let timesOfDay: [TimeOfDayMood]
    public let activities: [ActivityImpact]
    public let summary: DaylioSummary?

    public static let stabilityNote = "Daylio's own mood stability formula is not public. This score uses the mean squared successive difference (MSSD) of daily mood averages, the same measure as Insights, so the numbers may differ from Daylio's."

    /// Builds the report from Daylio check-ins only. Returns nil when there are none.
    public static func make(checkIns all: [CheckIn], summary: DaylioSummary?,
                            calendar: Calendar = .current) -> DaylioReport? {
        let checkIns = all.filter { $0.isFromDaylio && (1...5).contains($0.mood) }.sorted { $0.date < $1.date }
        guard let first = checkIns.first, let last = checkIns.last else { return nil }

        var byDay: [Date: [Int]] = [:]
        for c in checkIns { byDay[calendar.startOfDay(for: c.date), default: []].append(c.mood) }
        let daily = byDay.keys.sorted().map { DailyMood(day: $0, average: mean(byDay[$0]!)) }

        // Longest run of consecutive days.
        var longest = 0, run = 0
        var previous: Date?
        for d in daily {
            if let p = previous, calendar.date(byAdding: .day, value: 1, to: p) == d.day { run += 1 } else { run = 1 }
            longest = max(longest, run)
            previous = d.day
        }

        // Monthly mood and stability.
        var byMonth: [Date: [DailyMood]] = [:]
        for d in daily {
            let month = calendar.date(from: calendar.dateComponents([.year, .month], from: d.day)) ?? d.day
            byMonth[month, default: []].append(d)
        }
        var monthMoodByMonth: [Date: [Int]] = [:]
        for c in checkIns {
            let month = calendar.date(from: calendar.dateComponents([.year, .month], from: c.date)) ?? c.date
            monthMoodByMonth[month, default: []].append(c.mood)
        }
        let monthly = monthMoodByMonth.keys.sorted().map {
            MonthValue(month: $0, value: mean(monthMoodByMonth[$0]!), days: byMonth[$0]?.count ?? 0)
        }
        let monthlyStability = byMonth.keys.sorted().compactMap { month -> MonthValue? in
            guard let s = stability(byMonth[month]!) else { return nil }
            return MonthValue(month: month, value: Double(s.score), days: s.days)
        }

        var counts = [Int](repeating: 0, count: 5)
        for c in checkIns { counts[c.mood - 1] += 1 }

        var years: [Int: [Date: Double]] = [:]
        for d in daily { years[calendar.component(.year, from: d.day), default: [:]][d.day] = d.average }
        let pixels = years.keys.sorted().map { YearPixels(year: $0, days: years[$0]!) }

        var weekdayMoods: [Int: [Int]] = [:]
        var partMoods: [TimeOfDay: [Int]] = [:]
        for c in checkIns {
            weekdayMoods[calendar.component(.weekday, from: c.date), default: []].append(c.mood)
            partMoods[TimeOfDay.of(hour: calendar.component(.hour, from: c.date)), default: []].append(c.mood)
        }
        let symbols = calendar.weekdaySymbols
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        let weekdays = order.map { w in
            WeekdayMood(weekday: w, name: symbols[w - 1], average: weekdayMoods[w].map(mean),
                        count: weekdayMoods[w]?.count ?? 0)
        }
        let parts = TimeOfDay.allCases.map {
            TimeOfDayMood(part: $0, average: partMoods[$0].map(mean), count: partMoods[$0]?.count ?? 0)
        }

        var tagCounts: [String: Int] = [:]
        for c in checkIns { for t in Set(c.tags ?? []) { tagCounts[t, default: 0] += 1 } }
        let activities = tagCounts.filter { $0.value >= minimumActivityUses }.keys.map { name -> ActivityImpact in
            var with: [Int] = [], without: [Int] = []
            for c in checkIns {
                if (c.tags ?? []).contains(name) { with.append(c.mood) } else { without.append(c.mood) }
            }
            return ActivityImpact(name: name, count: with.count, withAverage: mean(with),
                                  withoutAverage: without.isEmpty ? nil : mean(without))
        }
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }

        return DaylioReport(
            entryCount: checkIns.count, daysLogged: daily.count, firstDate: first.date, lastDate: last.date,
            averageMood: mean(checkIns.map(\.mood)), longestRun: longest, daylioLongestChain: summary?.longestChain,
            monthlyMood: monthly, moodCounts: counts, yearPixels: pixels, stability: stability(daily),
            monthlyStability: monthlyStability, weekdays: weekdays, timesOfDay: parts, activities: activities,
            summary: summary)
    }

    /// MSSD of successive daily averages mapped to 0–100 as in `MoodStability` (score = (1 − MSSD/4) × 100).
    /// Nil with fewer than `MoodStability.minimumDays` days.
    public static func stability(_ daily: [DailyMood]) -> Stability? {
        guard daily.count >= MoodStability.minimumDays else { return nil }
        var sum = 0.0
        for i in 1..<daily.count {
            let d = daily[i].average - daily[i - 1].average
            sum += d * d
        }
        let mssd = sum / Double(daily.count - 1)
        let score = Int(max(0, min(100, (1 - mssd / 4) * 100)).rounded())
        return Stability(score: score, mssd: mssd, days: daily.count)
    }

    private static func mean(_ values: [Int]) -> Double {
        values.isEmpty ? 0 : Double(values.reduce(0, +)) / Double(values.count)
    }
}
