import SwiftUI
import Charts
import RenewedMindKit

/// A Daylio-style analysis of imported Daylio entries. Everything is computed on the device.
struct DaylioReportView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            if let report = model.daylioReport {
                VStack(alignment: .leading, spacing: 16) {
                    overview(report)
                    monthlyChart(report)
                    moodCount(report)
                    pixels(report)
                    stability(report)
                    weekdays(report)
                    timeOfDay(report)
                    activities(report)
                    goals(report)
                }
                .padding()
            } else {
                Text("Import a Daylio backup in Settings to see this report.")
                    .foregroundStyle(.secondary)
                    .padding()
            }
        }
        .background(AppBackground())
        .navigationTitle("Daylio report")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Sections

    private func overview(_ r: DaylioReport) -> some View {
        Card {
            SectionLabel(title: "Overview", systemImage: "list.bullet.rectangle")
            LabeledContent("Entries", value: "\(r.entryCount)")
                .accessibilityIdentifier("daylio.entries")
            LabeledContent("Days logged", value: "\(r.daysLogged)")
            LabeledContent("From", value: r.firstDate.formatted(date: .abbreviated, time: .omitted))
            LabeledContent("To", value: r.lastDate.formatted(date: .abbreviated, time: .omitted))
            LabeledContent("Average mood", value: String(format: "%.2f", r.averageMood))
            LabeledContent("Longest run of days", value: "\(r.longestRun)")
            if let chain = r.daylioLongestChain {
                LabeledContent("Daylio's longest chain", value: "\(chain)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("daylio.overview")
    }

    private func monthlyChart(_ r: DaylioReport) -> some View {
        Card {
            SectionLabel(title: "Average mood by month", systemImage: "chart.xyaxis.line")
            Chart(r.monthlyMood) { m in
                LineMark(x: .value("Month", m.month, unit: .month), y: .value("Mood", m.value))
                    .foregroundStyle(Palette.teal)
                PointMark(x: .value("Month", m.month, unit: .month), y: .value("Mood", m.value))
                    .foregroundStyle(Palette.teal)
            }
            .chartYScale(domain: 1.0...5.0)
            .frame(height: 170)
            .accessibilityLabel("Average mood by month chart")
            .accessibilityIdentifier("daylio.monthlyChart")
        }
    }

    private func moodCount(_ r: DaylioReport) -> some View {
        Card {
            SectionLabel(title: "Mood count", systemImage: "chart.bar")
            ForEach((1...5).reversed(), id: \.self) { mood in
                let count = r.moodCounts[mood - 1]
                HStack(spacing: 10) {
                    Text(CheckIn.moodEmoji[mood - 1])
                    GeometryReader { proxy in
                        Capsule().fill(MoodColor.color(Double(mood)))
                            .frame(width: max(4, proxy.size.width * CGFloat(count) / CGFloat(max(1, r.moodCounts.max() ?? 1))))
                    }
                    .frame(height: 12)
                    Text("\(count)").font(.caption.monospacedDigit()).frame(width: 44, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(CheckIn.moodLabels[mood - 1]): \(count)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("daylio.moodCount")
    }

    private func pixels(_ r: DaylioReport) -> some View {
        Card {
            SectionLabel(title: "Year in Pixels", systemImage: "square.grid.3x3")
            ForEach(r.yearPixels.reversed()) { year in
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(year.year)).font(.subheadline.weight(.semibold))
                    YearPixelsGrid(year: year)
                        .frame(height: 12 * 9)
                        .accessibilityLabel("\(year.year): \(year.days.count) days logged")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("daylio.pixels")
    }

    private func stability(_ r: DaylioReport) -> some View {
        Card {
            SectionLabel(title: "Mood stability", systemImage: "metronome")
            if let s = r.stability {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(s.score)").font(.largeTitle.weight(.bold)).foregroundStyle(Palette.teal)
                        .accessibilityIdentifier("daylio.stabilityScore")
                    Text("/ 100 across \(s.days) days").font(.subheadline)
                }
            }
            if !r.monthlyStability.isEmpty {
                Chart(r.monthlyStability) { m in
                    BarMark(x: .value("Month", m.month, unit: .month), y: .value("Stability", m.value))
                        .foregroundStyle(m.value >= 50 ? Palette.teal : Palette.rose)
                }
                .chartYScale(domain: 0...100)
                .frame(height: 140)
                .accessibilityLabel("Mood stability by month chart")
            }
            Text("Months with at least \(MoodStability.minimumDays) logged days. Changes are measured between consecutive logged days, even when days in between were not logged. \(DaylioReport.stabilityNote) This describes a pattern; it is not a diagnosis.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("daylio.stabilityNote")
        }
    }

    private func weekdays(_ r: DaylioReport) -> some View {
        Card {
            SectionLabel(title: "Mood by weekday", systemImage: "calendar")
            Chart(r.weekdays.filter { $0.average != nil }) { w in
                BarMark(x: .value("Day", String(w.name.prefix(3))), y: .value("Mood", w.average ?? 0))
                    .foregroundStyle(MoodColor.color(w.average ?? 3))
            }
            .chartYScale(domain: 0...5)
            .frame(height: 140)
            .accessibilityLabel("Mood by weekday chart")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("daylio.weekdays")
    }

    private func timeOfDay(_ r: DaylioReport) -> some View {
        Card {
            SectionLabel(title: "Mood by time of day", systemImage: "clock")
            ForEach(r.timesOfDay) { t in
                LabeledContent("\(t.part.title) (\(t.part.hours))",
                               value: t.average.map { String(format: "%.2f · %d", $0, t.count) } ?? "–")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("daylio.timeOfDay")
    }

    private func activities(_ r: DaylioReport) -> some View {
        Card {
            SectionLabel(title: "Activities and mood", systemImage: "figure.walk")
            if r.activities.isEmpty {
                Text("No activity was used at least \(DaylioReport.minimumActivityUses) times.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(r.activities.prefix(25)) { a in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(a.name).font(.subheadline.weight(.semibold))
                            Spacer()
                            if let diff = a.difference {
                                Text(String(format: "%+.2f", diff))
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(diff >= 0 ? Palette.teal : Palette.rose)
                            }
                        }
                        Text("\(a.count)× · with \(String(format: "%.2f", a.withAverage)) · without \(a.withoutAverage.map { String(format: "%.2f", $0) } ?? "–")")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                Text("Average mood on entries with each activity compared with entries without it. This shows association, not cause.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("daylio.activities")
    }

    @ViewBuilder
    private func goals(_ r: DaylioReport) -> some View {
        if let s = r.summary, s.goalCount > 0 || s.goalCheckIns > 0 || s.achievementsTotal > 0 {
            Card {
                SectionLabel(title: "Goals and achievements", systemImage: "target")
                if s.goalCount > 0 || s.goalCheckIns > 0 {
                    LabeledContent("Goal check-ins", value: "\(s.goalCheckIns)")
                    LabeledContent("Successful weeks", value: "\(s.goalSuccessWeeks)")
                }
                if s.achievementsTotal > 0 {
                    LabeledContent("Achievements unlocked", value: "\(s.achievementsUnlocked) of \(s.achievementsTotal)")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("daylio.goals")
        }
    }
}

/// Mood 1 (rose) … 5 (teal).
enum MoodColor {
    static func color(_ mood: Double) -> Color {
        let colors: [Color] = [Palette.rose, .orange, .yellow, .mint, Palette.teal]
        let index = Int(mood.rounded()) - 1
        return colors[max(0, min(4, index))]
    }
}

/// One row per month, one cell per day; empty days are faint.
struct YearPixelsGrid: View {
    let year: DaylioReport.YearPixels
    /// Same calendar the report used to build its day keys.
    private let calendar = Calendar.current

    var body: some View {
        Canvas { context, size in
            let cell = min(size.width / 31, size.height / 12)
            let gap = max(1, cell * 0.12)
            for month in 1...12 {
                for day in 1...31 {
                    guard let date = calendar.date(from: DateComponents(year: year.year, month: month, day: day)),
                          calendar.component(.month, from: date) == month else { continue }
                    let rect = CGRect(x: CGFloat(day - 1) * cell, y: CGFloat(month - 1) * cell,
                                      width: cell - gap, height: cell - gap)
                    let color = year.days[calendar.startOfDay(for: date)].map(MoodColor.color) ?? Color.secondary.opacity(0.15)
                    context.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(color))
                }
            }
        }
    }
}
