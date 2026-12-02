import SwiftUI

struct ProfileView: View {
    @Environment(AppStore.self) private var store
    @Environment(AccountStore.self) private var account: AccountStore?
    @Environment(\.appPalette) private var palette
    @State private var edit: Edit?
    @State private var error: AppError?

    private enum Edit: Hashable, Identifiable {
        case details(fallbackIcon: String, allowsAvatarEditing: Bool)
        case phone, email, password
        var id: Self { self }
    }

    var body: some View {
        List {
            if let profile = store.data?.profile {
                ForEach(store.configuration.profileSections) { section in
                    let items = section.items.filter { item in
                        switch item.id {
                        case .purchases: !store.purchases.catalog.products.isEmpty
                        case .signOut: account != nil
                        default: true
                        }
                    }
                    if !items.isEmpty {
                        Section {
                            ForEach(items) { item in
                                row(item, profile: profile).listRowBackground(palette.surface)
                            }
                        } header: {
                            if let title = section.title { Text(title) }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .centeredContent(maximumWidth: AppLayout.formWidth)
        .navigationTitle("Profile")
        .sheet(item: $edit) { edit in
            if let profile = store.data?.profile {
                switch edit {
                case let .details(fallbackIcon, allowsAvatarEditing):
                    ProfileForm(profile: profile, fallbackIcon: fallbackIcon, allowsAvatarEditing: allowsAvatarEditing)
                        .appPageTheme(.profileForm, inheritsParent: true)
                case .phone:
                    ContactForm(channel: .phone, value: profile.phone ?? "")
                        .appPageTheme(.phoneForm, inheritsParent: true)
                case .email:
                    ContactForm(channel: .email, value: profile.email ?? "")
                        .appPageTheme(.emailForm, inheritsParent: true)
                case .password:
                    PasswordForm().appPageTheme(.passwordForm, inheritsParent: true)
                }
            }
        }
        .appErrorAlert($error)
    }

    @ViewBuilder
    private func row(_ item: ProfileItem, profile: Profile) -> some View {
        switch item {
        case let .details(title, icon, allowsAvatarEditing):
            Button {
                edit = .details(fallbackIcon: icon, allowsAvatarEditing: allowsAvatarEditing)
            } label: {
                HStack(spacing: 14) {
                    ProfileAvatar(source: profile.avatar.map(MediaImageSource.attachment), size: 48, fallbackIcon: icon)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        if profile.nickname.isEmpty {
                            Text(title).font(.headline)
                        } else {
                            Text(profile.nickname).font(.headline)
                            Text(title).font(.subheadline).foregroundStyle(palette.secondaryText)
                        }
                    }
                    Spacer()
                    Image(systemName: "pencil").foregroundStyle(palette.secondaryText).accessibilityHidden(true)
                }
                .padding(.vertical, 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-details-button")
        case let .phone(title, icon):
            contactRow(title, icon: icon, value: profile.phone, destination: .phone)
        case let .email(title, icon):
            contactRow(title, icon: icon, value: profile.email, destination: .email)
        case let .password(title, icon):
            Button { edit = .password } label: {
                Label(title, systemImage: icon)
            }
        case let .addresses(title, icon):
            NavigationLink {
                AddressList().appPageTheme(.addresses)
            } label: {
                Label(title, systemImage: icon)
            }
        case let .language(title, icon):
            Picker(selection: Binding(
                get: { store.data?.profile.language ?? profile.language },
                set: { language in
                    Task {
                        do { try await store.perform(.setLanguage(language)) }
                        catch { self.error = error as? AppError ?? .storage }
                    }
                }
            )) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.name).tag(language)
                }
            } label: {
                Label(title, systemImage: icon)
            }
        case let .support(title, icon):
            if let thread = store.data?.threads.first(where: { $0.kind == .support }) {
                if store.configuration.hasTab(.messages) {
                    Button { store.openMessages(thread: .support) } label: {
                        Label(title, systemImage: icon)
                    }
                } else {
                    NavigationLink {
                        ConversationView(threadID: thread.id).appPageTheme(.conversation)
                    } label: {
                        Label(title, systemImage: icon)
                    }
                }
            }
        case let .purchases(title, icon):
            NavigationLink {
                PurchasesView().appPageTheme(.purchases)
            } label: {
                Label(title, systemImage: icon)
            }
        case .signOut:
            if let account {
                Button(role: .destructive) {
                    Task {
                        do { try await account.signOut() }
                        catch { self.error = error as? AppError ?? .server }
                    }
                } label: {
                    Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                }
                .disabled(account.isBusy)
            }
        case let .custom(_, content):
            content()
        }
    }

    private func contactRow(_ title: LocalizedStringKey, icon: String, value: String?, destination: Edit) -> some View {
        Button { edit = destination } label: {
            LabeledContent {
                contactValue(value)
            } label: {
                Label(title, systemImage: icon)
            }
        }
    }

    @ViewBuilder
    private func contactValue(_ value: String?) -> some View {
        if let value {
            Text(value).lineLimit(1)
        } else {
            Text("Unlinked")
        }
    }
}

private struct ContactForm: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appPalette) private var palette
    @State private var value: String
    @State private var code = ""
    @State private var demoCode: String?
    @State private var codeRequested = false
    @State private var requesting = false
    @State private var error: AppError?
    let channel: ContactChannel

    init(channel: ContactChannel, value: String) {
        self.channel = channel
        _value = State(initialValue: value)
    }

    var body: some View {
        let fieldLabel: LocalizedStringKey = channel == .phone ? "Phone number" : "Email address"
        let requestLabel: LocalizedStringKey = codeRequested ? "Resend code" : "Send verification code"
        FormSheet(title: channel == .phone ? "Link phone" : "Link email",
                  canSave: codeRequested && !code.trimmed.isEmpty && !requesting) {
            try await store.perform(.bind(channel, value: value, code: code))
        } fields: {
            Section {
                TextField(fieldLabel, text: $value)
                    .keyboardType(channel == .phone ? .phonePad : .emailAddress)
                    .textContentType(channel == .phone ? .telephoneNumber : .emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(requesting)
                    .onChange(of: value) {
                        code = ""
                        demoCode = nil
                        codeRequested = false
                        error = nil
                    }
                Button(requestLabel) {
                    Task { await requestCode() }
                }
                .disabled(value.trimmed.isEmpty || requesting)
                if requesting { ProgressView() }
                if codeRequested {
                    TextField("Verification code", text: $code)
                        .textContentType(.oneTimeCode)
                        .keyboardType(.numberPad)
                }
            } footer: {
                if let error {
                    Text(error.label).foregroundStyle(palette.danger)
                } else if let demoCode {
                    Text("Demo code: \(demoCode)")
                } else if codeRequested {
                    Text("Check your phone or email for the verification code.")
                }
            }
        }
    }

    @MainActor
    private func requestCode() async {
        guard !requesting else { return }
        requesting = true
        error = nil
        defer { requesting = false }
        do {
            demoCode = try await store.requestVerification(channel, value: value)
            codeRequested = true
        } catch {
            self.error = error as? AppError ?? .storage
        }
    }
}

private struct PasswordForm: View {
    @Environment(AppStore.self) private var store
    @State private var current = ""
    @State private var new = ""
    @State private var confirmation = ""

    var body: some View {
        FormSheet(title: "Change password",
                  canSave: !current.isEmpty && !new.isEmpty && !confirmation.isEmpty) {
            guard new == confirmation else { throw AppError.mismatchedPassword }
            try await store.perform(.changePassword(current: current, new: new))
        } fields: {
            Section {
                SecureField("Current password", text: $current).textContentType(.password)
                SecureField("New password", text: $new).textContentType(.newPassword)
                SecureField("Confirm new password", text: $confirmation).textContentType(.newPassword)
            } footer: {
                if let hint = store.demoPasswordHint {
                    Text("Initial demo password: \(hint)")
                }
            }
        }
    }
}
