import SwiftUI
import RenewedMindKit

/// All reading plans.
struct ReadingPlansView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        List {
            Section {
                Text("Short, practical readings on building Christ-centered habits: tiny steps, clear plans, helpful surroundings, and grace to begin again.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Section("Plans") {
                ForEach(ReadingPlans.all) { plan in
                    NavigationLink {
                        ReadingPlanView(plan: plan)
                    } label: {
                        ReadingPlanRow(plan: plan, completed: model.completedReadings)
                    }
                    .accessibilityIdentifier("readings.plan.\(plan.id)")
                }
            }
        }
        .navigationTitle("Growth readings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ReadingPlanRow: View {
    let plan: ReadingPlan
    let completed: Set<String>

    var body: some View {
        let done = plan.readings.filter { completed.contains($0.id) }.count
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.title).font(.headline)
                Text(plan.subtitle).font(.subheadline).foregroundStyle(.secondary)
                ProgressView(value: ReadingPlans.progress(of: plan, completed: completed))
                    .tint(Palette.teal)
                Text("\(done) of \(plan.readings.count) read")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: plan.symbol).foregroundStyle(Palette.teal)
        }
        .padding(.vertical, 2)
    }
}

/// One plan's chapters, with progress.
struct ReadingPlanView: View {
    @EnvironmentObject private var model: AppModel
    let plan: ReadingPlan

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(plan.subtitle).font(.subheadline).foregroundStyle(.secondary)
                    ProgressView(value: ReadingPlans.progress(of: plan, completed: model.completedReadings))
                        .tint(Palette.teal)
                    if let next = ReadingPlans.nextReading(in: plan, completed: model.completedReadings) {
                        NavigationLink {
                            ReadingView(reading: next, plan: plan)
                        } label: {
                            Label("Continue: \(next.title)", systemImage: "book")
                                .font(.subheadline.weight(.semibold))
                        }
                        .accessibilityIdentifier("readings.continue")
                    } else {
                        Label("Plan complete. Keep practicing the habits you chose.", systemImage: "checkmark.seal.fill")
                            .font(.subheadline)
                            .foregroundStyle(Palette.teal)
                    }
                }
                .padding(.vertical, 4)
            }
            Section("Readings") {
                ForEach(Array(plan.readings.enumerated()), id: \.element.id) { index, reading in
                    NavigationLink {
                        ReadingView(reading: reading, plan: plan)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: model.completedReadings.contains(reading.id) ? "checkmark.circle.fill" : "\(index + 1).circle")
                                .font(.title3)
                                .foregroundStyle(model.completedReadings.contains(reading.id) ? Palette.teal : .secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(reading.title).font(.headline)
                                Text(reading.bigIdea).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                    }
                    .accessibilityIdentifier("reading.\(reading.id)")
                }
            }
        }
        .navigationTitle(plan.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A single reading, laid out as idea, Scripture, science, and a habit to try.
struct ReadingView: View {
    @EnvironmentObject private var model: AppModel
    let reading: Reading
    let plan: ReadingPlan
    @State private var journaling = false

    var body: some View {
        let isDone = model.completedReadings.contains(reading.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(reading.bigIdea)
                    .font(.system(.title3, design: .serif).weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("reading.bigIdea")
                ForEach(reading.body, id: \.self) { paragraph in
                    Text(paragraph)
                        .font(.system(.body, design: .serif))
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("“\(reading.verse)”")
                        .font(.system(.body, design: .serif))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Text(reading.reference).font(.caption.weight(.semibold)).foregroundStyle(Palette.gold)
                        Spacer()
                        Text("BSB").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .background(Palette.verseBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityElement(children: .combine)
                Card {
                    SectionLabel(title: "Try this", systemImage: "sparkles", color: Palette.teal)
                    habitRow("Two-minute version", reading.tinyHabit, "timer")
                    habitRow("Habit stack", reading.habitStack, "link")
                    habitRow("Make it easy", reading.makeItEasy, "house")
                }
                .accessibilityIdentifier("reading.tryThis")
                Card {
                    SectionLabel(title: "The research", systemImage: "flask")
                    Text(reading.science)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(reading.citations, id: \.self) { id in
                        if let citation = model.library.citation(id: id) { CitationRow(citation: citation) }
                    }
                }
                Card {
                    SectionLabel(title: "Reflect", systemImage: "questionmark.bubble", color: Palette.gold)
                    Text(reading.reflection)
                        .font(.system(.headline, design: .serif))
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Write in journal") { journaling = true }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityIdentifier("reading.journal")
                }
                Button {
                    model.setReading(reading.id, completed: !isDone)
                } label: {
                    Label(isDone ? "Completed" : "Mark as read", systemImage: isDone ? "checkmark.circle.fill" : "circle")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("reading.complete")
                Text("Ideas here draw on habit research (for example, Wood & Rünger, 2016; Lally et al., 2010). Written for Renewed Mind.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(AppBackground())
        .navigationTitle(reading.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $journaling) {
            JournalComposer(prompt: reading.reflection).environmentObject(model)
        }
    }

    private func habitRow(_ title: String, _ text: String, _ symbol: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(Palette.teal)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(text).font(.body).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
