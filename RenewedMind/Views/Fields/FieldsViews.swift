import SwiftUI
import RenewedMindKit

/// How Scripture speaks to every field of knowledge, with honest limits.
struct FieldsListView: View {
    private let content = ScriptureFields.shared

    var body: some View {
        List {
            Section {
                Text("Christians have long spoken of two books from one Author: Scripture and creation. Here is how Scripture connects with the sciences, the humanities, and the arts — and where those connections stop.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Section("Meditation") {
                ForEach(content.meditations) { meditation in
                    NavigationLink {
                        MeditationView(meditation: meditation)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(meditation.formula)
                                .font(.system(.headline, design: .monospaced))
                                .foregroundStyle(Palette.teal)
                            Text(meditation.title).font(.headline)
                            Text("\(meditation.reference) · \(meditation.verse)")
                                .font(.caption)
                                .foregroundStyle(Palette.gold)
                        }
                        .padding(.vertical, 2)
                    }
                    .accessibilityIdentifier("fields.meditation.\(meditation.id)")
                }
            }
            Section("Foundations") {
                ForEach(content.principles) { principle in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(principle.title).font(.headline)
                        Text(principle.detail).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
            ForEach(content.groups, id: \.name) { group in
                Section(group.name) {
                    ForEach(group.fields) { field in
                        NavigationLink {
                            FieldDetailView(field: field)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(field.title).font(.headline)
                                    Text(field.connection).font(.subheadline).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: field.symbol).foregroundStyle(Palette.teal)
                            }
                        }
                        .accessibilityIdentifier("fields.\(field.id)")
                    }
                }
            }
        }
        .navigationTitle("Scripture and every field")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FieldDetailView: View {
    let field: ScriptureFields.Field

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(field.connection)
                    .font(.system(.title3, design: .serif).weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                verseCard(reference: field.reference, verse: field.verse)
                Card {
                    SectionLabel(title: "How Scripture connects", systemImage: "link", color: Palette.teal)
                    Text(field.analysis)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("field.analysis")
                }
                if let people = field.people, !people.isEmpty {
                    Card {
                        SectionLabel(title: "Faith in this field", systemImage: "person.2")
                        ForEach(people, id: \.self) { person in
                            Label(person, systemImage: "circle.fill").labelStyle(StepLabelStyle())
                        }
                    }
                }
                Card {
                    SectionLabel(title: "Practice", systemImage: "leaf", color: Palette.gold)
                    Text(field.practice).fixedSize(horizontal: false, vertical: true)
                }
                Card {
                    SectionLabel(title: "What this doesn't claim", systemImage: "scalemass", color: Palette.rose)
                    Text(field.limits)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("field.limits")
                }
            }
            .padding()
        }
        .background(AppBackground())
        .navigationTitle(field.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MeditationView: View {
    let meditation: ScriptureFields.Meditation

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(meditation.formula)
                    .font(.system(.title2, design: .monospaced).weight(.semibold))
                    .foregroundStyle(Palette.teal)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .accessibilityLabel("The limit of 1 over x, as x approaches zero from the right, is positive infinity")
                    .accessibilityIdentifier("meditation.formula")
                verseCard(reference: meditation.reference, verse: meditation.verse)
                ForEach(meditation.body, id: \.self) { paragraph in
                    Text(paragraph)
                        .font(.system(.body, design: .serif))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Card {
                    SectionLabel(title: "An honest note", systemImage: "scalemass", color: Palette.rose)
                    Text(meditation.honestNote)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding()
        }
        .background(AppBackground())
        .navigationTitle(meditation.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private func verseCard(reference: String, verse: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        Text("“\(verse)”")
            .font(.system(.body, design: .serif))
            .fixedSize(horizontal: false, vertical: true)
        HStack {
            Text(reference).font(.caption.weight(.semibold)).foregroundStyle(Palette.gold)
            Spacer()
            Text("BSB").font(.caption2).foregroundStyle(.secondary)
        }
    }
    .padding(14)
    .background(Palette.verseBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .accessibilityElement(children: .combine)
}
