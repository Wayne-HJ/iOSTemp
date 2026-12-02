import SwiftUI

struct FormSheet<Fields: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @State private var saving = false
    @State private var error: AppError?

    let title: LocalizedStringKey
    var canSave = true
    let save: () async throws -> Void
    @ViewBuilder let fields: () -> Fields

    var body: some View {
        AppSheet(title: title) {
            Form {
                fields().listRowBackground(palette.surface)
                if let error {
                    Section { Text(error.label).foregroundStyle(palette.danger) }
                        .listRowBackground(palette.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .centeredContent(maximumWidth: AppLayout.formWidth)
            .disabled(saving)
        } actions: {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }.disabled(saving)
            }
            ToolbarItem(placement: .confirmationAction) {
                if saving {
                    ProgressView()
                } else {
                    Button("Save") { Task { await submit() } }.disabled(!canSave)
                }
            }
        }
        .interactiveDismissDisabled(saving)
    }

    @MainActor
    private func submit() async {
        guard !saving else { return }
        saving = true
        error = nil
        defer { saving = false }
        do {
            try await save()
            dismiss()
        } catch {
            self.error = error as? AppError ?? .storage
        }
    }
}

extension AppError {
    var label: LocalizedStringKey {
        switch self {
        case .missingFields: "Complete the required fields."
        case .invalidPhone: "Enter a valid phone number."
        case .invalidEmail: "Enter a valid email address."
        case .invalidCode: "The code is incorrect or expired. Request a new code if needed."
        case .shortPassword: "Use at least 8 characters for the new password."
        case .mismatchedPassword: "The new passwords do not match."
        case .incorrectPassword: "The current password is incorrect."
        case .unavailable: "This item is no longer available."
        case .invalidMedia: "This attachment could not be opened."
        case .mediaTooLarge: "Choose an attachment up to 100 MB."
        case .emptyMessage: "Enter a message or add an attachment."
        case .recordingDenied: "Allow microphone access in Settings, or attach an audio file."
        case .recordingFailed: "The recording could not be saved."
        case .storage: "The operation failed. Please try again."
        case .authenticationRequired: "Your session is not authorized. Please sign in again."
        case .invalidCredentials: "The email or password is incorrect."
        case .emailInUse: "An account already uses this email address."
        case .network: "Check your connection and try again."
        case .invalidResponse: "The server returned an unreadable response."
        case .server: "The server could not complete the request. Please try again."
        }
    }
}

struct AppErrorAlert: ViewModifier {
    @Binding var error: AppError?

    func body(content: Content) -> some View {
        content.alert("Unable to complete", isPresented: Binding(
            get: { error != nil },
            set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            if let error { Text(error.label) }
        }
    }
}

extension View {
    func appErrorAlert(_ error: Binding<AppError?>) -> some View {
        modifier(AppErrorAlert(error: error))
    }
}
