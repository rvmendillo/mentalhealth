import SwiftUI
import RenewedMindKit

struct CheckInSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var mood: Int
    @State private var factors: Set<CheckInFactor> = []
    @State private var note = ""
    @State private var energy: Int?
    @State private var stress: Int?
    @State private var sleepHours = 7.5
    @State private var loggedSleep = false

    init(initialMood: Int) {
        _mood = State(initialValue: min(max(initialMood, 1), 5))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("How are you feeling?")
                            .font(.headline)
                        HStack {
                            ForEach(1...5, id: \.self) { value in
                                Button {
                                    mood = value
                                    Haptics.tap()
                                } label: {
                                    VStack(spacing: 4) {
                                        Text(CheckIn.moodEmoji[value - 1])
                                            .font(.system(size: 36))
                                            .opacity(mood == value ? 1 : 0.45)
                                            .scaleEffect(mood == value ? 1.12 : 1)
                                        Text(CheckIn.moodLabels[value - 1])
                                            .font(.caption2)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.7)
                                            .foregroundStyle(mood == value ? Palette.teal : .secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Mood: \(CheckIn.moodLabels[value - 1])")
                                .accessibilityAddTraits(mood == value ? .isSelected : [])
                                .accessibilityIdentifier("checkin.mood.\(value)")
                            }
                        }
                    }
                    scaleSection(title: "Energy", low: "Drained", high: "Energized", id: "energy", value: $energy)
                    scaleSection(title: "Stress", low: "Calm", high: "Very stressed", id: "stress", value: $stress)
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Log last night's sleep", isOn: $loggedSleep)
                            .font(.headline)
                            .accessibilityIdentifier("checkin.sleepToggle")
                        if loggedSleep {
                            Stepper(value: $sleepHours, in: 0...14, step: 0.5) {
                                Text("\(sleepHours, specifier: "%.1f") hours")
                            }
                            .accessibilityIdentifier("checkin.sleep")
                        }
                    }
                    factorSection(title: "What's weighing on you?", factors: CheckInFactor.challenges, color: Palette.rose)
                    factorSection(title: "What's going well?", factors: CheckInFactor.strengths, color: Palette.teal)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Anything else? (optional)")
                            .font(.headline)
                        TextField("A word or two about today", text: $note, axis: .vertical)
                            .lineLimit(2...5)
                            .padding(12)
                            .background(Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .accessibilityIdentifier("checkin.note")
                    }
                    Text("Check-ins personalize your recommendations. Everything stays on this device.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .background(AppBackground())
            .navigationTitle("Check in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let ordered = CheckInFactor.allCases.filter { factors.contains($0) }
                        model.addCheckIn(mood: mood, factors: ordered, note: note, energy: energy,
                                         sleepHours: loggedSleep ? sleepHours : nil, stress: stress)
                        dismiss()
                    }
                    .accessibilityIdentifier("checkin.save")
                }
            }
        }
    }

    private func scaleSection(title: String, low: String, high: String, id: String,
                              value: Binding<Int?>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { level in
                    Button {
                        value.wrappedValue = value.wrappedValue == level ? nil : level
                        Haptics.tap()
                    } label: {
                        Text("\(level)")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(value.wrappedValue == level ? Palette.teal : Palette.card,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(value.wrappedValue == level ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title) \(level) of 5")
                    .accessibilityAddTraits(value.wrappedValue == level ? .isSelected : [])
                    .accessibilityIdentifier("checkin.\(id).\(level)")
                }
            }
            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private func factorSection(title: String, factors list: [CheckInFactor], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            FlowLayout(spacing: 8) {
                ForEach(list) { factor in
                    Button {
                        if factors.contains(factor) { factors.remove(factor) } else { factors.insert(factor) }
                        Haptics.tap()
                    } label: {
                        Chip(title: factor.title, isSelected: factors.contains(factor), color: color)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("checkin.factor.\(factor.rawValue)")
                }
            }
        }
    }
}
