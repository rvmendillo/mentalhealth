import SwiftUI
import RenewedMindKit

/// A free journal with mood tags and reflective prompts.
struct JournalView: View {
    @EnvironmentObject private var model: AppModel
    @State private var composing = false

    var body: some View {
        List {
            Section {
                let prompt = JournalPrompts.suggested(forMood: model.todaysCheckIn?.mood)
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(title: "Today's prompt", systemImage: prompt.category.symbol, color: Palette.gold)
                    Text(prompt.text).font(.system(.headline, design: .serif))
                    Button("Write") { composing = true }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("journal.new")
                }
                .padding(.vertical, 4)
            }
            if model.freeJournalEntries.isEmpty {
                Section {
                    Text("Your entries will appear here. Writing about what you feel and what you're thankful for is linked with better well-being.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                Section("Entries") {
                    ForEach(model.freeJournalEntries) { entry in
                        NavigationLink {
                            JournalEntryView(entry: entry)
                        } label: {
                            JournalEntryRow(entry: entry)
                        }
                        .accessibilityIdentifier("journal.entry")
                    }
                    .onDelete { offsets in
                        let ids = Set(offsets.map { model.freeJournalEntries[$0].id })
                        model.deleteJournalEntries(ids: ids)
                    }
                }
            }
        }
        .navigationTitle("Journal")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    composing = true
                } label: {
                    Label("New entry", systemImage: "square.and.pencil")
                }
            }
        }
        .sheet(isPresented: $composing) {
            JournalComposer().environmentObject(model)
        }
    }
}

struct JournalEntryRow: View {
    let entry: JournalEntry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(entry.mood.map { CheckIn.moodEmoji[$0 - 1] } ?? "📝").font(.title2)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.responses.first ?? "")
                    .lineLimit(2)
                    .font(.body)
                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct JournalEntryView: View {
    let entry: JournalEntry

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(entry.date.formatted(date: .complete, time: .shortened))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let mood = entry.mood {
                    Label("Feeling \(CheckIn.moodLabels[mood - 1].lowercased())", systemImage: "heart")
                        .font(.subheadline.weight(.semibold))
                }
                if let prompt = entry.prompt {
                    Text(prompt)
                        .font(.system(.headline, design: .serif))
                        .foregroundStyle(Palette.gold)
                }
                Text(entry.responses.joined(separator: "\n\n"))
                    .font(.body)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .background(AppBackground())
        .navigationTitle("Entry")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct JournalComposer: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var mood: Int?
    @State private var prompt: JournalPrompt?
    @State private var category: JournalPrompt.Category?
    @State private var customPrompt: String?
    @State private var shuffle = 0
    private let initialPrompt: String?

    init(prompt: String? = nil) {
        initialPrompt = prompt
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("How are you feeling?").font(.headline)
                        HStack {
                            ForEach(1...5, id: \.self) { value in
                                Button {
                                    mood = mood == value ? nil : value
                                    if prompt == nil || category == nil { prompt = JournalPrompts.suggested(forMood: mood) }
                                } label: {
                                    Text(CheckIn.moodEmoji[value - 1])
                                        .font(.system(size: 32))
                                        .opacity(mood == value ? 1 : 0.4)
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Mood: \(CheckIn.moodLabels[value - 1])")
                                .accessibilityAddTraits(mood == value ? .isSelected : [])
                                .accessibilityIdentifier("journal.mood.\(value)")
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Need a prompt?").font(.headline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(JournalPrompt.Category.allCases) { item in
                                    Button {
                                        category = item
                                        let options = JournalPrompts.prompts(in: item)
                                        shuffle += 1
                                        prompt = options[shuffle % options.count]
                                        customPrompt = nil
                                    } label: {
                                        Chip(title: item.title, isSelected: category == item, color: Palette.teal)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("journal.category.\(item.rawValue)")
                                }
                            }
                        }
                        if let text = prompt?.text ?? customPrompt {
                            HStack(alignment: .top) {
                                Text(text)
                                    .font(.system(.body, design: .serif))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("journal.prompt")
                                Spacer()
                                Button {
                                    self.prompt = nil
                                    category = nil
                                    customPrompt = nil
                                } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                }
                                .accessibilityLabel("Remove prompt")
                            }
                            .padding(12)
                            .background(Palette.verseBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                    TextField("Write freely…", text: $text, axis: .vertical)
                        .lineLimit(8...30)
                        .padding(12)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityIdentifier("journal.text")
                    Text("Your journal stays on this device.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .background(AppBackground())
            .navigationTitle("New entry")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let initialPrompt, customPrompt == nil, prompt == nil {
                    customPrompt = initialPrompt
                } else if prompt == nil && customPrompt == nil {
                    prompt = JournalPrompts.suggested(forMood: model.todaysCheckIn?.mood)
                }
                if mood == nil { mood = model.todaysCheckIn?.mood }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.saveFreeJournal(text: text, mood: mood, prompt: prompt?.text ?? customPrompt)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("journal.save")
                }
            }
        }
    }
}
