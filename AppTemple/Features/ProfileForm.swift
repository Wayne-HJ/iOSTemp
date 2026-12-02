import PhotosUI
import SwiftUI

struct ProfileAvatar: View {
    @Environment(\.appPalette) private var palette

    let source: MediaImageSource?
    let size: CGFloat
    var fallbackIcon = "person.crop.circle.fill"

    var body: some View {
        MediaImageView(source: source, maximumPixelSize: 384) { phase in
            switch phase {
            case .image(let image):
                image
                    .resizable()
                    .scaledToFill()
            default:
                Image(systemName: fallbackIcon)
                    .font(.system(size: size * 0.82))
                    .foregroundStyle(palette.accent)
            }
        }
        .frame(width: size, height: size)
        .background(palette.accent.opacity(0.08), in: Circle())
        .clipShape(Circle())
    }
}

struct ProfileForm: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appPalette) private var palette
    @Environment(\.appTheme) private var theme
    @State private var nickname: String
    @State private var bio: String
    @State private var savedText: (nickname: String, bio: String)
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var avatarChange: AvatarChange?
    @State private var photoError: AppError?
    @State private var savedTextBeforePhoto = false

    private let profile: Profile
    private let fallbackIcon: String
    private let allowsAvatarEditing: Bool

    private enum AvatarChange {
        case replace(MediaDraft), remove
    }

    init(profile: Profile, fallbackIcon: String, allowsAvatarEditing: Bool) {
        self.profile = profile
        self.fallbackIcon = fallbackIcon
        self.allowsAvatarEditing = allowsAvatarEditing
        _nickname = State(initialValue: profile.nickname)
        _bio = State(initialValue: profile.bio)
        _savedText = State(initialValue: (profile.nickname, profile.bio))
    }

    private var preview: MediaImageSource? {
        switch avatarChange {
        case .replace(let draft): .file(draft.url)
        case .remove: nil
        case nil: profile.avatar.map(MediaImageSource.attachment)
        }
    }

    private var hasTextChanges: Bool {
        (nickname.trimmed, bio.trimmed) != (savedText.nickname.trimmed, savedText.bio.trimmed)
    }

    private var canSave: Bool {
        selectedPhoto == nil && (hasTextChanges ? !nickname.trimmed.isEmpty : avatarChange != nil)
    }

    var body: some View {
        FormSheet(title: "Personal details", canSave: canSave, save: save) {
            avatarSection
            Section {
                TextField("Nickname", text: $nickname).textContentType(.nickname)
                TextField("Bio (optional)", text: $bio, axis: .vertical).lineLimit(3...6)
            }
        }
        .task(id: selectedPhoto) {
            await prepareSelection()
        }
    }

    private var avatarSection: some View {
        let colors = theme.palette(for: .avatarForm, inheriting: palette)
        let image = ProfileAvatar(source: preview, size: 96, fallbackIcon: fallbackIcon)
        return Section {
            Group {
                if allowsAvatarEditing {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        image.overlay(alignment: .bottomTrailing) {
                            Image(systemName: "pencil.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(colors.accent)
                                .background(colors.surface, in: Circle())
                        }
                        .accessibilityHidden(true)
                    }
                    .buttonStyle(.plain)
                    .disabled(selectedPhoto != nil)
                    .accessibilityLabel("Change profile photo")
                    .accessibilityIdentifier("profile-avatar-button")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    if selectedPhoto != nil {
                        ProgressView("Preparing photo")
                    } else if preview != nil {
                        Button("Remove photo", role: .destructive) {
                            photoError = nil
                            savedTextBeforePhoto = false
                            avatarChange = profile.avatar == nil ? nil : .remove
                        }
                    }
                } else {
                    image.accessibilityLabel("Profile photo").frame(maxWidth: .infinity).padding(.vertical, 10)
                }
            }
            .listRowBackground(colors.surface)
            .environment(\.appPalette, colors)
            .tint(colors.accent)
        } footer: {
            if let photoError { Text(photoError.label).foregroundStyle(colors.danger) }
            if savedTextBeforePhoto {
                Text("Your profile details were saved. Retry to finish updating your photo.")
                    .foregroundStyle(colors.secondaryText)
            }
        }
    }

    @MainActor
    private func save() async throws {
        let savesText = hasTextChanges
        if savesText {
            try await store.perform(.updateProfile(nickname: nickname, bio: bio))
            savedText = (nickname, bio)
        }
        do {
            switch avatarChange {
            case .replace(let draft): try await store.perform(.setAvatar(draft))
            case .remove: try await store.perform(.setAvatar(nil))
            case nil: break
            }
        } catch {
            savedTextBeforePhoto = savedTextBeforePhoto || savesText
            throw error
        }
    }

    @MainActor
    private func prepareSelection() async {
        guard let selection = selectedPhoto else { return }
        photoError = nil
        defer {
            if !Task.isCancelled && selectedPhoto == selection { selectedPhoto = nil }
        }
        do {
            guard let media = try await selection.loadTransferable(type: PickedMedia.self) else {
                throw AppError.invalidMedia
            }
            let source = media.draft
            let prepared = try await Task.detached(priority: .userInitiated) {
                try MediaDraft.prepareAvatar(source)
            }.value
            try Task.checkCancellation()
            avatarChange = .replace(prepared)
        } catch {
            if !Task.isCancelled { photoError = error as? AppError ?? .invalidMedia }
        }
    }
}
