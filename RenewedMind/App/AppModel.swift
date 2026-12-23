import Foundation
import SwiftUI
import RenewedMindKit

/// The app's single source of truth. Owns the stored data and coordinates the engines.
@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var data: AppData
    @Published var alertMessage: String?
    @Published private(set) var hasClaudeKey: Bool
    @Published var selectedTab: AppTab = .today
    /// A newly earned badge, shown briefly as a celebration banner.
    @Published var celebratedBadge: Badge?
    @Published private(set) var isCompanionTyping = false

    let library: ContentLibrary
    let isUITesting: Bool
    private let store: DataStore
    private let keychain: KeychainStore
    private let keys: DataKeyStore?
    /// True when the saved data's key opens only with Face ID.
    @Published private(set) var faceIDLock: Bool
    private let coordinator: ReframeCoordinator
    private let recommender: RecommendationEngine

    convenience init(store: DataStore, keys: DataKeyStore? = nil, library: ContentLibrary = .shared,
                     keychain: KeychainStore = KeychainStore(), isUITesting: Bool = false) {
        self.init(store: store, loaded: store.load(), keys: keys, library: library, keychain: keychain,
                  isUITesting: isUITesting)
    }

    /// With data the caller already loaded from `store` (the launch gate loads once).
    init(store: DataStore, loaded: (AppData, DataStore.LoadOutcome), keys: DataKeyStore? = nil,
         library: ContentLibrary = .shared, keychain: KeychainStore = KeychainStore(), isUITesting: Bool = false) {
        self.store = store
        self.keys = keys
        self.faceIDLock = keys?.isLockOn ?? false
        self.library = library
        self.keychain = keychain
        self.isUITesting = isUITesting
        self.coordinator = ReframeCoordinator(library: library)
        self.recommender = RecommendationEngine(library: library)
        let (loadedData, outcome) = loaded
        self.data = loadedData
        self.hasClaudeKey = isUITesting ? false : (keychain.load() != nil)
        if case .recoveredFromCorruption = outcome {
            alertMessage = "Your saved data couldn't be read, so a fresh journal was started. The unreadable file was kept on this device."
        }
    }

    // MARK: Persistence

    func update(_ mutate: (inout AppData) -> Void) {
        let before = data
        mutate(&data)
        persist()
        if let badge = Achievements.newlyEarned(before: before, after: data).first {
            celebratedBadge = badge
        }
    }

    private func persist() {
        do {
            try store.save(data)
        } catch {
            alertMessage = "Couldn't save: \(error.localizedDescription)"
        }
    }

    // MARK: Face ID lock

    /// Rewraps the data key for the Face ID-only key (on) or the device key (off). Face ID is asked first;
    /// if it is cancelled nothing changes.
    func setFaceIDLock(_ on: Bool) async {
        guard on != faceIDLock else { return }
        guard let keys, let cipher = store.cipher as? VaultCipher else {
            alertMessage = "Face ID lock isn't available right now."
            return
        }
        do {
            try await keys.setLock(on, key: cipher.key)
            faceIDLock = keys.isLockOn
        } catch {
            faceIDLock = keys.isLockOn
            alertMessage = on ? "Face ID lock wasn't turned on." : "Face ID lock wasn't turned off."
        }
    }

    // MARK: Profile & onboarding

    var displayName: String {
        let name = data.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "friend" : name
    }

    func completeOnboarding(name: String) {
        update {
            $0.profile.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            $0.profile.hasCompletedOnboarding = true
        }
    }

    func setName(_ name: String) {
        update { $0.profile.name = name }
    }

    // MARK: Affirmations

    var dailyAffirmation: Affirmation { library.dailyAffirmation(for: Date()) }

    func toggleFavorite(_ id: String) {
        update { $0.toggleFavorite(id) }
        Haptics.tap()
    }

    func isFavorite(_ id: String) -> Bool { data.isFavorite(id) }

    var favoriteAffirmations: [Affirmation] { data.favorites.compactMap { library.affirmation(id: $0) } }

    // MARK: Check-ins

    var todaysCheckIn: CheckIn? {
        data.checkIns.filter { Calendar.current.isDateInToday($0.date) }.max { $0.date < $1.date }
    }

    func addCheckIn(mood: Int, factors: [CheckInFactor], note: String,
                    energy: Int? = nil, sleepHours: Double? = nil, stress: Int? = nil) {
        update {
            $0.checkIns.append(CheckIn(mood: mood, factors: factors,
                                       note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                                       energy: energy, sleepHours: sleepHours, stress: stress))
        }
        Haptics.success()
    }

    /// Today's energy estimate, or nil before any check-in today.
    var todaysEnergy: EnergyReading? {
        guard todaysCheckIn != nil else { return nil }
        return EnergyModel.reading(for: Date(), data: data, library: library)
    }

    var energyHistory: [EnergyReading] { EnergyModel.history(days: 14, data: data, library: library) }

    var moodStability: MoodStability? { MoodStability.compute(data.checkIns) }

    /// UI-testing only: a week of earlier check-ins so trends, stability and energy have data.
    func seedSampleHistory() {
        guard isUITesting else { return }
        let moods = [3, 4, 3, 4, 2, 4, 3]
        update { data in
            for (offset, mood) in moods.enumerated() {
                let date = Calendar.current.date(byAdding: .day, value: -(offset + 1), to: Date()) ?? Date()
                data.checkIns.append(CheckIn(date: date, mood: mood, energy: 3 + offset % 2,
                                             sleepHours: 6.5 + Double(offset % 3) * 0.5, stress: 2 + offset % 3))
            }
        }
    }

    var needsGentleCheckIn: Bool { MoodAnalytics.sustainedLowMood(data.checkIns) }

    // MARK: Companion chat

    var chatMessages: [ChatMessage] { data.chat }

    func sendChat(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isCompanionTyping else { return }
        update { $0.chat.append(ChatMessage(role: .user, text: String(trimmed.prefix(4_000)))) }
        isCompanionTyping = true
        defer { isCompanionTyping = false }
        let responder = AIRouter.companion(mode: data.settings.aiMode, model: data.settings.claudeModel,
                                           apiKey: isUITesting ? nil : keychain.load())
        let reply = await CompanionCoordinator(library: library).reply(history: data.chat, ai: responder)
        update { $0.chat.append(reply) }
        Haptics.tap()
    }

    func clearChat() {
        update { $0.chat.removeAll() }
    }

    // MARK: Journal

    var freeJournalEntries: [JournalEntry] {
        data.journal.filter(\.isFreeJournal).sorted { $0.date > $1.date }
    }

    func saveFreeJournal(text: String, mood: Int?, prompt: String?) {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        update { $0.journal.append(JournalEntry(practiceID: JournalEntry.freeJournalID, responses: [body], mood: mood, prompt: prompt)) }
        Haptics.success()
    }

    func deleteJournalEntries(ids: Set<UUID>) {
        update { $0.journal.removeAll { ids.contains($0.id) } }
    }

    // MARK: Readings

    var completedReadings: Set<String> { Set(data.completedReadings) }

    func setReading(_ id: String, completed: Bool) {
        update { data in
            data.completedReadings.removeAll { $0 == id }
            if completed { data.completedReadings.append(id) }
        }
        if completed { Haptics.success() }
    }

    // MARK: Milestones

    var badgeProgress: [BadgeProgress] { Achievements.progress(data: data) }
    var longestStreak: Int { Achievements.longestStreak(activityDates: data.activityDates) }

    // MARK: Reframing

    var aiChoice: AIRouter.Choice {
        AIRouter.choose(mode: data.settings.aiMode, model: data.settings.claudeModel,
                        apiKey: isUITesting ? nil : keychain.load())
    }

    func reframe(_ thought: String) async -> ReframeResult {
        let choice = aiChoice
        var result = await coordinator.reframe(thought, ai: choice.reframer)
        if result.notice == nil, let note = choice.note {
            result.notice = note
        }
        return result
    }

    @discardableResult
    func saveReframe(thought: String, emotion: String, intensityBefore: Int?, intensityAfter: Int?,
                     result: ReframeResult, ownBalancedThought: String) -> ReframeEntry {
        let entry = ReframeEntry(thought: thought, emotion: emotion, intensityBefore: intensityBefore,
                                 intensityAfter: intensityAfter, result: result,
                                 ownBalancedThought: ownBalancedThought.trimmingCharacters(in: .whitespacesAndNewlines))
        update { $0.reframes.append(entry) }
        Haptics.success()
        return entry
    }

    func deleteReframes(ids: Set<UUID>) {
        update { $0.reframes.removeAll { ids.contains($0.id) } }
    }

    var recentReframes: [ReframeEntry] { data.reframes.sorted { $0.date > $1.date } }

    // MARK: Practices

    /// Recommendations are re-sampled when the day or the person's activity changes, and stay stable
    /// between screen refreshes in the meantime.
    func recommendations(count: Int = 3) -> [Recommendation] {
        let context = RecommendationContext.from(data: data, library: library)
        let day = ContentLibrary.dayNumber(for: Date(), calendar: .current)
        let ratings = data.practiceStats.values.reduce(0.0) { $0 + $1.ratings }
        let key = "\(day)-\(data.checkIns.count)-\(data.sessions.count)-\(data.reframes.count)-\(ratings)"
        var rng = SplitMix64(seed: isUITesting ? 7 : TextTools.stableHash(key))
        return recommender.recommend(context: context, count: count, using: &rng)
    }

    @discardableResult
    func recordSession(practiceID: String, seconds: Int) -> UUID {
        let session = PracticeSession(practiceID: practiceID, seconds: seconds)
        update { $0.record(session: session) }
        return session.id
    }

    func setFeedback(_ feedback: PracticeFeedback, sessionID: UUID) {
        update { $0.setFeedback(feedback, forSession: sessionID) }
    }

    func saveJournal(practiceID: String, responses: [String]) {
        let entry = JournalEntry(practiceID: practiceID, responses: responses.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) })
        guard !entry.isEmpty else { return }
        update { $0.journal.append(entry) }
    }

    func journalEntries(for practiceID: String) -> [JournalEntry] {
        data.journal.filter { $0.practiceID == practiceID }.sorted { $0.date > $1.date }
    }

    /// Practices the person has rated, best first.
    var practicesThatHelp: [HelpfulPractice] {
        var items: [HelpfulPractice] = []
        for (id, stats) in data.practiceStats where stats.ratings > 0 {
            guard let practice = library.practice(id: id) else { continue }
            let score = RecommendationEngine.posteriorMean(level: practice.evidenceLevel, stats: stats)
            items.append(HelpfulPractice(practice: practice, score: score, ratings: stats.ratings))
        }
        return items.sorted { $0.score == $1.score ? $0.practice.title < $1.practice.title : $0.score > $1.score }
    }

    // MARK: Well-being

    func saveWHO5(answers: [Int]) throws -> WHO5Result {
        let result = try WHO5Result(answers: answers)
        update { $0.wellbeing.append(result) }
        return result
    }

    var latestWHO5: WHO5Result? { data.wellbeing.max { $0.date < $1.date } }

    var flourish: FlourishSnapshot { FlourishCalculator.snapshot(data: data, library: library) }

    var streak: Int { MoodAnalytics.streak(activityDates: data.activityDates) }

    // MARK: Settings

    func setAIMode(_ mode: AIMode) { update { $0.settings.aiMode = mode } }

    func setClaudeModel(_ model: ClaudeModel) { update { $0.settings.claudeModel = model } }

    func saveAPIKey(_ key: String) {
        do {
            try keychain.save(key)
            hasClaudeKey = keychain.load() != nil
        } catch {
            alertMessage = "Couldn't save the key: \(error.localizedDescription)"
        }
    }

    func removeAPIKey() {
        keychain.delete()
        hasClaudeKey = false
    }

    func setReminder(enabled: Bool, hour: Int, minute: Int) async {
        if enabled {
            let granted = await NotificationService.requestAuthorization()
            guard granted else {
                update { $0.settings.reminderEnabled = false }
                alertMessage = "Notifications are turned off for Renewed Mind. You can allow them in the Settings app."
                return
            }
        }
        update {
            $0.settings.reminderEnabled = enabled
            $0.settings.reminderHour = hour
            $0.settings.reminderMinute = minute
        }
        await refreshReminders()
    }

    /// Re-plans the next week of reminders (called on launch so each day keeps its own affirmation).
    func refreshReminders() async {
        guard !isUITesting else { return }
        if data.settings.reminderEnabled {
            let plan = ReminderPlanner.plan(from: Date(), hour: data.settings.reminderHour,
                                            minute: data.settings.reminderMinute, calendar: .current, library: library)
            await NotificationService.schedule(plan)
        } else {
            await NotificationService.cancelAll()
        }
    }

    var crisisRegion: CrisisRegion {
        let code = data.settings.regionOverride ?? Locale.current.region?.identifier
        return CrisisDirectory.region(for: code)
    }

    func setRegionOverride(_ code: String?) { update { $0.settings.regionOverride = code } }

    // MARK: Daylio import

    /// Imports a Daylio backup the person picked. Read on the device only; nothing is sent anywhere.
    /// Imports a picked file. With `announce`, the result shows in the app's root alert; screens presented over the
    /// root (Settings is a sheet) pass `false` and show the returned message themselves.
    @discardableResult
    func importDaylio(from url: URL, announce: Bool = true) -> (ok: Bool, message: String) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let file = try Data(contentsOf: url)
            return importDaylio(file, announce: announce)
        } catch {
            return finish((false, "Couldn't open the file: \(error.localizedDescription)"), announce: announce)
        }
    }

    @discardableResult
    func importDaylio(_ file: Data, announce: Bool = true) -> (ok: Bool, message: String) {
        var copy = data
        do {
            let result = try copy.importDaylio(file)
            update { $0 = copy }
            return finish((true, Self.importMessage(result)), announce: announce)
        } catch {
            return finish((false, (error as? LocalizedError)?.errorDescription ?? "This file couldn't be imported."), announce: announce)
        }
    }

    private func finish(_ outcome: (ok: Bool, message: String), announce: Bool) -> (ok: Bool, message: String) {
        if announce { alertMessage = outcome.message }
        return outcome
    }

    static func importMessage(_ result: DaylioImportResult) -> String {
        var parts = ["Imported \(result.added) \(result.added == 1 ? "entry" : "entries") from Daylio."]
        if result.alreadyImported > 0 { parts.append("\(result.alreadyImported) were already here.") }
        if result.skipped > 0 { parts.append("\(result.skipped) with an unknown mood were skipped.") }
        return parts.joined(separator: " ")
    }

    /// UI-testing only: imports the synthetic sample backup.
    func importSampleDaylio() {
        guard isUITesting else { return }
        importDaylio(DaylioSample.standard())
    }

    /// UI-testing only: writes the sample backup to a file and imports it through the same path as the file picker.
    func importSampleDaylioFromFile() -> (ok: Bool, message: String) {
        guard isUITesting else { return (false, "") }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sample.daylio")
        do {
            try DaylioSample.standard().write(to: url, options: .atomic)
            return importDaylio(from: url, announce: false)
        } catch {
            return (false, "Couldn't open the file: \(error.localizedDescription)")
        }
    }

    /// The person's own Daylio backup, sealed with their passphrase and bundled with the app (Tools/seal_daylio.py).
    var hasBundledDaylio: Bool { SealedDaylioBackup.bundled() != nil }

    /// Opens the bundled backup with the passphrase and imports it. The caller shows the message (it is presented
    /// over the root, where the root alert cannot appear).
    func loadBundledDaylio(passphrase: String) async -> (ok: Bool, message: String) {
        guard let file = SealedDaylioBackup.bundled() else { return (false, "No backup is bundled with this app.") }
        do {
            let backup = try await Task.detached(priority: .userInitiated) {
                try SealedDaylioBackup.open(file, passphrase: passphrase)
            }.value
            return importDaylio(backup, announce: false)
        } catch {
            return (false, (error as? LocalizedError)?.errorDescription ?? "The backup couldn't be opened.")
        }
    }

    var hasDaylioEntries: Bool { data.hasDaylioEntries }

    var daylioReport: DaylioReport? { DaylioReport.make(checkIns: data.checkIns, summary: data.daylio) }

    // MARK: Data

    func exportFileURL() -> URL? {
        do {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("RenewedMind-export.json")
            try DataStore.exportJSON(data).write(to: url, options: .atomic)
            return url
        } catch {
            alertMessage = "Couldn't export: \(error.localizedDescription)"
            return nil
        }
    }

    func deleteAllData() {
        var deleted = true
        do {
            try store.deleteAll()
        } catch {
            deleted = false
            alertMessage = "Couldn't delete: \(error.localizedDescription)"
        }
        if deleted, let keys {
            // The data key's wrap goes too; a new key (lock off) seals whatever is saved next.
            keys.reset()
            faceIDLock = false
            do {
                store.cipher = try keys.makeNewDataKey()
            } catch {
                store.refuseSaves() // never fall back to plain JSON
                alertMessage = "A new encryption key couldn't be made, so nothing will be saved until the app is reopened."
            }
        }
        keychain.delete()
        hasClaudeKey = false
        data = AppData()
        selectedTab = .today
        Task { await NotificationService.cancelAll() }
    }
}

struct HelpfulPractice: Identifiable {
    let practice: Practice
    let score: Double
    let ratings: Double
    var id: String { practice.id }
}

enum AppTab: Hashable {
    case today, renew, practices, library, insights
}
