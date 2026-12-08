import SwiftUI
import RenewedMindKit

/// An ongoing conversation with a caring, Christ-centered companion.
struct CompanionView: View {
    @EnvironmentObject private var model: AppModel
    @State private var draft = ""
    @State private var showingHelp = false
    @State private var confirmingClear = false
    @FocusState private var composerFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        bubble(ChatMessage(id: Self.greetingID, role: .companion, text: CompanionCoordinator.greeting))
                        ForEach(model.chatMessages) { message in
                            bubble(message)
                        }
                        if model.isCompanionTyping {
                            HStack(spacing: 6) {
                                ProgressView()
                                Text("Listening…").font(.subheadline).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 4)
                            .accessibilityIdentifier("chat.typing")
                        }
                        Color.clear.frame(height: 1).id(Self.bottomID)
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: model.chatMessages.count) { _, _ in
                    withAnimation { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
                .onChange(of: model.isCompanionTyping) { _, _ in
                    withAnimation { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
                .onAppear { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
            }
            composer
        }
        .background(AppBackground())
        .navigationTitle("Companion")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingHelp = true
                    } label: {
                        Label("Get help now", systemImage: "heart.text.square")
                    }
                    Button(role: .destructive) {
                        confirmingClear = true
                    } label: {
                        Label("Clear conversation", systemImage: "trash")
                    }
                    .disabled(model.chatMessages.isEmpty)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Conversation options")
                .accessibilityIdentifier("chat.menu")
            }
        }
        .confirmationDialog("Clear this conversation?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear conversation", role: .destructive) { model.clearChat() }
        } message: {
            Text("This deletes the messages from this device.")
        }
        .sheet(isPresented: $showingHelp) {
            CrisisResourcesView().environmentObject(model)
        }
    }

    private static let greetingID = UUID(uuidString: "00000000-0000-0000-0000-00000000C0DE")!
    private static let bottomID = "chat.bottom"

    private var composer: some View {
        VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Share what's on your heart", text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .focused($composerFocused)
                    .accessibilityIdentifier("chat.input")
                Button {
                    let text = draft
                    draft = ""
                    Task { await model.sendChat(text) }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(canSend ? Palette.teal : Color.secondary.opacity(0.5))
                }
                .disabled(!canSend)
                .accessibilityLabel("Send")
                .accessibilityIdentifier("chat.send")
            }
            Text("Not a substitute for professional care. In crisis, call or text your local crisis line.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !model.isCompanionTyping
    }

    @ViewBuilder
    private func bubble(_ message: ChatMessage) -> some View {
        let isUser = message.role == .user
        VStack(alignment: isUser ? .trailing : .leading, spacing: 8) {
            Text(message.text)
                .font(.body)
                .foregroundStyle(isUser ? Color.white : Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(isUser ? Palette.teal : Palette.card,
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .frame(maxWidth: 520, alignment: isUser ? .trailing : .leading)
                .textSelection(.enabled)
                .accessibilityIdentifier(isUser ? "chat.user" : "chat.companion")
            if message.showsCrisisResources {
                Button {
                    showingHelp = true
                } label: {
                    Label("Talk to someone now", systemImage: "phone.fill")
                }
                .buttonStyle(SecondaryButtonStyle(color: Palette.rose))
                .accessibilityIdentifier("chat.crisis")
            }
            if let id = message.affirmationID, let affirmation = model.library.affirmation(id: id) {
                NavigationLink {
                    AffirmationDetailView(affirmation: affirmation)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(affirmation.affirmation)
                            .font(.system(.subheadline, design: .serif).weight(.semibold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        Text(affirmation.reference)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.gold)
                    }
                    .padding(12)
                    .frame(maxWidth: 420, alignment: .leading)
                    .background(Palette.verseBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chat.affirmation")
            }
            if let id = message.practiceID, let practice = model.library.practice(id: id) {
                NavigationLink {
                    PracticeDetailView(practice: practice)
                } label: {
                    Label("Try: \(practice.title)", systemImage: "leaf")
                        .font(.subheadline.weight(.semibold))
                }
                .accessibilityIdentifier("chat.practice")
            }
            if !isUser, let source = message.source, source != .offline {
                Text(source.title).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
    }
}
