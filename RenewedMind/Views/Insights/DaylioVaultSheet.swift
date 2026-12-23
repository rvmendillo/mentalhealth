import SwiftUI
import RenewedMindKit

/// Opens the person's own Daylio backup, bundled with the app and sealed with their passphrase.
struct DaylioVaultSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var passphrase = ""
    @State private var error: String?
    @State private var working = false
    @State private var imported: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Passphrase", text: $passphrase)
                        .textContentType(.password)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                        .submitLabel(.go)
                        .onSubmit(open)
                        .accessibilityIdentifier("vault.passphrase")
                    if let error {
                        Text(error)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("vault.error")
                    }
                } footer: {
                    Text("Your Daylio backup is stored in the app encrypted (AES-256-GCM). It opens only with your passphrase, on this device. Nothing is sent anywhere.")
                }
                Section {
                    Button {
                        open()
                    } label: {
                        if working { ProgressView() } else { Text("Load my Daylio history") }
                    }
                    .disabled(passphrase.isEmpty || working)
                    .accessibilityIdentifier("vault.open")
                }
            }
            .alert("Daylio history", isPresented: Binding(
                get: { imported != nil },
                set: { if !$0 { imported = nil; dismiss() } }
            )) {
                Button("OK", role: .cancel) { imported = nil; dismiss() }
            } message: {
                Text(imported ?? "")
            }
            .navigationTitle("Daylio history")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func open() {
        guard !passphrase.isEmpty, !working else { return }
        working = true
        error = nil
        Task {
            let outcome = await model.loadBundledDaylio(passphrase: passphrase)
            working = false
            if outcome.ok {
                passphrase = ""
                imported = outcome.message
            } else {
                error = outcome.message
            }
        }
    }
}
