import SwiftUI
import RenewedMindKit

/// "Who God made you to be": sensitivity, character, and a radiant presence.
struct GuideListView: View {
    var body: some View {
        List {
            Section {
                Text("Portraits of three kinds of people — their traits, healthy habits, and lifestyle — read through Scripture and research. Our strength and worth come from Christ, not from becoming a certain type of person.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Section("Portraits") {
                ForEach(CharacterGuide.sections) { section in
                    NavigationLink {
                        GuideDetailView(section: section)
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(section.title).font(.headline)
                                Text(section.subtitle).font(.subheadline).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: section.symbol).foregroundStyle(Palette.teal)
                        }
                    }
                    .accessibilityIdentifier("guide.\(section.id)")
                }
            }
            Section("Growth readings") {
                NavigationLink {
                    ReadingPlansView()
                } label: {
                    Label("Habits of grace and plans for each portrait", systemImage: "book")
                }
                .accessibilityIdentifier("guide.readings")
            }
            Section("What they share") {
                ForEach(CharacterGuide.synthesis) { trait in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(trait.title).font(.headline)
                        Text(trait.detail).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Who Almighty God made you to be")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GuideDetailView: View {
    @EnvironmentObject private var model: AppModel
    let section: GuideSection

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(section.subtitle)
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(.secondary)
                Text(section.overview)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("guide.overview")
                Card {
                    SectionLabel(title: "What the evidence says", systemImage: "flask", color: Palette.teal)
                    Text(section.evidenceNote).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    ForEach(section.citations, id: \.self) { id in
                        if let citation = model.library.citation(id: id) { CitationRow(citation: citation) }
                    }
                }
                traitCard("Characteristics", "person.text.rectangle", section.characteristics)
                traitCard("Healthy habits", "leaf", section.healthyHabits)
                Card {
                    SectionLabel(title: "Lifestyle", systemImage: "house")
                    ForEach(section.lifestyle, id: \.self) { item in
                        Label(item, systemImage: "circle.fill").labelStyle(StepLabelStyle())
                    }
                }
                Card {
                    SectionLabel(title: "Watch out for", systemImage: "exclamationmark.triangle", color: Palette.rose)
                    ForEach(section.watchOutFor, id: \.self) { item in
                        Label(item, systemImage: "circle.fill").labelStyle(StepLabelStyle())
                    }
                }
                Card {
                    SectionLabel(title: "In Christ", systemImage: "cross", color: Palette.gold)
                    Text(section.inChrist)
                        .font(.system(.body, design: .serif))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let plan = ReadingPlans.plan(forGuideSection: section.id) {
                    NavigationLink {
                        ReadingPlanView(plan: plan)
                    } label: {
                        ReadingPlanRow(plan: plan, completed: model.completedReadings)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Palette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("guide.plan.\(plan.id)")
                }
                SectionLabel(title: "Affirmations to stand on", systemImage: "book.closed", color: Palette.gold)
                ForEach(section.affirmationIDs, id: \.self) { id in
                    if let affirmation = model.library.affirmation(id: id) { AffirmationRow(affirmation: affirmation) }
                }
            }
            .padding()
        }
        .background(AppBackground())
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func traitCard(_ title: String, _ symbol: String, _ traits: [GuideSection.Trait]) -> some View {
        Card {
            SectionLabel(title: title, systemImage: symbol)
            ForEach(traits) { trait in
                VStack(alignment: .leading, spacing: 2) {
                    Text(trait.title).font(.headline)
                    Text(trait.detail).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// Body-battery–style energy and mood stability, with their reasons.
struct EnergyCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let reading = model.todaysEnergy
        Card {
            HStack {
                SectionLabel(title: "Energy today", systemImage: "battery.75percent", color: Palette.teal)
                Spacer()
                if reading?.isEstimate == true {
                    Text("Estimate").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                }
            }
            if let reading {
                HStack(spacing: 16) {
                    ZStack {
                        Circle().stroke(Palette.teal.opacity(0.15), lineWidth: 10)
                        Circle().trim(from: 0, to: CGFloat(reading.score) / 100)
                            .stroke(color(reading.level), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text("\(reading.score)").font(.title2.weight(.bold)).monospacedDigit()
                    }
                    .frame(width: 76, height: 76)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Energy \(reading.score) out of 100")
                    .accessibilityIdentifier("energy.score")
                    VStack(alignment: .leading, spacing: 4) {
                        Text(reading.level.title).font(.headline)
                        Text(reading.level.guidance).font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(reading.contributors.filter { $0.label != "Baseline" }
                    .map { "\($0.label) \($0.points >= 0 ? "+" : "")\($0.points)" }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Check in with your sleep, energy, and stress to see today's energy estimate.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func color(_ level: EnergyReading.Level) -> Color {
        switch level {
        case .high: return Palette.teal
        case .moderate: return Palette.gold
        case .low, .depleted: return Palette.rose
        }
    }
}
