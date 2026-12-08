import WidgetKit
import SwiftUI
import RenewedMindKit

/// The day's Christ-centered affirmation on the Home Screen and Lock Screen.
/// It's computed from the bundled content, so it needs no shared data with the app.
struct AffirmationEntry: TimelineEntry {
    let date: Date
    let affirmation: String
    let reference: String
}

struct AffirmationProvider: TimelineProvider {
    static func entry(for date: Date) -> AffirmationEntry {
        let affirmation = ContentLibrary.shared.dailyAffirmation(for: date)
        return AffirmationEntry(date: date, affirmation: affirmation.affirmation, reference: affirmation.reference)
    }

    func placeholder(in context: Context) -> AffirmationEntry {
        AffirmationEntry(date: Date(), affirmation: "I can do all things through Christ who strengthens me.",
                         reference: "Philippians 4:13")
    }

    func getSnapshot(in context: Context, completion: @escaping (AffirmationEntry) -> Void) {
        completion(Self.entry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AffirmationEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let tomorrow = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: now) ?? now)
        let entries = [Self.entry(for: now), Self.entry(for: tomorrow)]
        let dayAfter = calendar.date(byAdding: .day, value: 1, to: tomorrow) ?? tomorrow
        completion(Timeline(entries: entries, policy: .after(dayAfter)))
    }
}

struct AffirmationWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AffirmationEntry

    private let gold = Color(red: 0.69, green: 0.50, blue: 0.15)
    private let teal = Color(red: 0.14, green: 0.44, blue: 0.47)

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.affirmation)
                    .font(.caption)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                Text(entry.reference).font(.caption2.weight(.semibold))
            }
        case .accessoryInline:
            Text(entry.affirmation)
        default:
            VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 10) {
                Label("Today", systemImage: "sun.max")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(teal)
                Text(entry.affirmation)
                    .font(.system(family == .systemSmall ? .footnote : .headline, design: .serif).weight(.semibold))
                    .minimumScaleFactor(0.7)
                    .lineLimit(family == .systemSmall ? 6 : 5)
                Spacer(minLength: 0)
                Text(entry.reference)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(gold)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

struct DailyAffirmationWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyAffirmation", provider: AffirmationProvider()) { entry in
            AffirmationWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Daily affirmation")
        .description("A Christ-centered affirmation and its verse, new each day.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct RenewedMindWidgets: WidgetBundle {
    var body: some Widget {
        DailyAffirmationWidget()
    }
}
