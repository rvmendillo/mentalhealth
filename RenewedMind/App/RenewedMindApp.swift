import SwiftUI
import UIKit
import RenewedMindKit

@main
struct RenewedMindApp: App {
    @StateObject private var gate = LaunchGate()
    @StateObject private var speaker = AffirmationSpeaker()

    var body: some Scene {
        WindowGroup {
            Group {
                if let model = gate.model {
                    RootView()
                        .environmentObject(model)
                } else {
                    LockView()
                }
            }
            .environmentObject(gate)
            .environmentObject(speaker)
            .tint(Palette.teal)
        }
    }
}

/// Opens the saved data's key before anything is shown (story 2). With the lock off this needs no prompt; with
/// "Lock with Face ID" on, the lock screen stays until Face ID opens the key. A cancelled or failed Face ID never
/// touches the saved file.
@MainActor
final class LaunchGate: ObservableObject {
    @Published private(set) var model: AppModel?
    @Published private(set) var isUnlocking = false
    @Published private(set) var lastAttemptFailed = false

    let isUITesting: Bool
    let keys: DataKeyStore
    private let store: DataStore
    private let arguments: [String]

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        self.arguments = arguments
        let isUITesting = arguments.contains("-uiTesting")
        self.isUITesting = isUITesting
        if isUITesting {
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("RenewedMindUITests", isDirectory: true)
                .appendingPathComponent("data.json")
            store = DataStore(fileURL: url)
            keys = DataKeyStore(service: "com.renewedmind.app.datakey.uitests")
            if arguments.contains("-resetData") {
                try? store.deleteAll()
                keys.reset()
            }
            UIView.setAnimationsEnabled(false)
        } else {
            let url = (try? DataStore.defaultURL())
                ?? FileManager.default.temporaryDirectory.appendingPathComponent("RenewedMind-data.json")
            store = DataStore(fileURL: url)
            keys = DataKeyStore()
        }
        Task { await unlock() }
        // The Keychain cannot be read before the first unlock: try again once protected data is available.
        protectedDataObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.unlock() }
        }
    }

    private var protectedDataObserver: NSObjectProtocol?

    /// Erases the saved file and keys and opens with a fresh key (the Face ID key may be gone for good).
    func startOver() async {
        guard model == nil else { return }
        do {
            try store.deleteAll()
        } catch {
            lastAttemptFailed = true
            return
        }
        keys.reset()
        await unlock()
    }

    var isLockOn: Bool { keys.isLockOn }

    func unlock() async {
        guard model == nil, !isUnlocking else { return }
        isUnlocking = true
        defer { isUnlocking = false }
        do {
            store.cipher = try await keys.openCipher()
        } catch {
            lastAttemptFailed = true // stays locked; the saved file is left alone
            return
        }
        let loaded = store.load()
        if loaded.1 == .locked {
            lastAttemptFailed = true
            return
        }
        lastAttemptFailed = false
        // One load: a moved-aside file (damaged file or wrap, REQ-11) reaches AppModel's recovery alert.
        let model = AppModel(store: store, loaded: loaded, keys: keys, isUITesting: isUITesting)
        if isUITesting {
            if arguments.contains("-skipOnboarding") && !model.data.profile.hasCompletedOnboarding {
                model.completeOnboarding(name: "Grace")
            }
            if arguments.contains("-seedHistory") { model.seedSampleHistory() }
            if arguments.contains("-importSampleDaylio") { model.importSampleDaylio() }
            model.setAIMode(arguments.contains("-onDeviceAI") ? .onDevice : .offline)
        }
        self.model = model
    }
}

/// Shown until the saved data's key is open.
struct LockView: View {
    @EnvironmentObject private var gate: LaunchGate
    @State private var confirmingStartOver = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 48))
                .foregroundStyle(Palette.teal)
            Text("Renewed Mind is locked")
                .font(.title2.bold())
            if gate.lastAttemptFailed {
                Text("Your journal is safe on this device. Unlock to continue.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                Task { await gate.unlock() }
            } label: {
                Label(gate.isLockOn ? "Unlock with Face ID" : "Unlock", systemImage: gate.isLockOn ? "faceid" : "lock.open")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(gate.isUnlocking)
            .accessibilityIdentifier("lock.unlock")
            Button("Start over", role: .destructive) { confirmingStartOver = true }
                .disabled(gate.isUnlocking)
                .accessibilityIdentifier("lock.startOver")
            Spacer()
        }
        .padding(32)
        .accessibilityIdentifier("lock.screen")
        .confirmationDialog("Erase and start over?", isPresented: $confirmingStartOver, titleVisibility: .visible) {
            Button("Erase all saved data", role: .destructive) {
                Task { await gate.startOver() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All saved data on this iPhone will be erased: check-ins, journal, and imported history. Use this only if Face ID can no longer unlock the app.")
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if model.data.profile.hasCompletedOnboarding {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .alert("Renewed Mind", isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
        .task { await model.refreshReminders() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refreshReminders() } }
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        TabView(selection: $model.selectedTab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max") }
                .tag(AppTab.today)
            RenewView()
                .tabItem { Label("Renew", systemImage: "arrow.triangle.2.circlepath") }
                .tag(AppTab.renew)
            PracticesView()
                .tabItem { Label("Practices", systemImage: "leaf") }
                .tag(AppTab.practices)
            LibraryView()
                .tabItem { Label("Library", systemImage: "books.vertical") }
                .tag(AppTab.library)
            InsightsView()
                .tabItem { Label("Insights", systemImage: "chart.xyaxis.line") }
                .tag(AppTab.insights)
        }
        .overlay(alignment: .top) {
            if let badge = model.celebratedBadge {
                BadgeBanner(badge: badge)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .task(id: badge) {
                        try? await Task.sleep(nanoseconds: 3_500_000_000)
                        withAnimation { model.celebratedBadge = nil }
                    }
            }
        }
        .animation(.easeInOut, value: model.celebratedBadge)
    }
}
