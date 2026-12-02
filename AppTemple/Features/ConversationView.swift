import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct ConversationView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appPalette) private var palette
    @State private var draftText = ""
    @State private var draftMedia: MediaDraft?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var choosingPhoto = false
    @State private var choosingFile = false
    @State private var recording = false
    @State private var preparingMedia = false
    @State private var actionInProgress = false
    @State private var preview: Attachment?
    @State private var error: AppError?

    let threadID: UUID

    var body: some View {
        Group {
            if let thread = store.thread(threadID) {
                messageList(thread)
                    .navigationTitle(thread.title)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        if thread.kind != .system { composer }
                    }
                    .toolbar {
                        if thread.kind != .system && store.demoPasswordHint != nil {
                            ToolbarItem(placement: .topBarTrailing) {
                                Menu {
                                    Button("Simulate incoming message") { run(.simulateIncoming(threadID)) }
                                } label: {
                                    Label("Conversation options", systemImage: "ellipsis.circle")
                                }
                                .disabled(actionInProgress)
                            }
                        }
                    }
                    .task(id: thread.messages.last?.id) {
                        do { try await store.perform(.markRead(threadID)) }
                        catch is CancellationError {}
                        catch { self.error = error as? AppError ?? .storage }
                    }
            } else {
                ContentUnavailableView("Conversation unavailable", systemImage: "bubble.left")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $preview) { AttachmentPreview(attachment: $0).appPageTheme(.attachmentPreview, inheritsParent: true) }
        .sheet(isPresented: $recording) {
            VoiceRecordingSheet { draftMedia = $0 }
                .appPageTheme(.voiceRecording, inheritsParent: true)
        }
        .photosPicker(isPresented: $choosingPhoto, selection: $selectedPhoto, matching: .any(of: [.images, .videos]))
        .onChange(of: selectedPhoto) {
            if let selectedPhoto { importPhoto(selectedPhoto) }
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.image, .audio, .movie, .video]) {
            importFile($0)
        }
        .appErrorAlert($error)
    }

    private func messageList(_ thread: MessageThread) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(thread.messages) { message in
                        MessageBubble(message: message, claimDisabled: actionInProgress) { attachment in
                            preview = attachment
                        } onClaim: { reward in
                            run(.claim(thread: threadID, reward: reward.id))
                        }
                        .id(message.id)
                    }
                }
                .padding(16)
                .centeredContent(maximumWidth: AppLayout.readingWidth)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: thread.messages.last?.id) { _, lastID in
                if let lastID { withAnimation { scroll.scrollTo(lastID, anchor: .bottom) } }
            }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if preparingMedia {
                ProgressView("Preparing attachment").font(.subheadline)
            } else if let draftMedia {
                HStack {
                    Label(draftMedia.fileName, systemImage: draftMedia.kind.icon)
                        .font(.subheadline).lineLimit(1)
                    Spacer()
                    Button(role: .destructive) { self.draftMedia = nil } label: {
                        Label("Remove attachment", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                    }
                    .disabled(actionInProgress)
                }
            }
            HStack(alignment: .bottom, spacing: 10) {
                Menu {
                    Button { choosingPhoto = true } label: {
                        Label("Photo or video", systemImage: "photo.on.rectangle")
                    }
                    Button { recording = true } label: {
                        Label("Record voice message", systemImage: "mic")
                    }
                    Button { choosingFile = true } label: {
                        Label("Choose file", systemImage: "folder")
                    }
                } label: {
                    Label("Add attachment", systemImage: "plus.circle")
                        .labelStyle(.iconOnly)
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .disabled(preparingMedia || actionInProgress)
                TextField("Message", text: $draftText, axis: .vertical)
                    .lineLimit(1...5)
                    .padding(10)
                    .frame(minHeight: 44)
                    .background(palette.background, in: RoundedRectangle(cornerRadius: 14))
                    .disabled(actionInProgress)
                Button {
                    run(.send(to: threadID, text: draftText, media: draftMedia), clearComposer: true)
                } label: {
                    Label("Send", systemImage: "arrow.up.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .disabled(actionInProgress || preparingMedia || (draftText.trimmed.isEmpty && draftMedia == nil))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .centeredContent(maximumWidth: AppLayout.readingWidth)
        .background(palette.surface)
    }

    @MainActor
    private func run(_ action: AppAction, clearComposer: Bool = false) {
        guard !actionInProgress else { return }
        actionInProgress = true
        Task {
            defer { actionInProgress = false }
            do {
                try await store.perform(action)
                if clearComposer {
                    draftText = ""
                    draftMedia = nil
                }
            } catch {
                self.error = error as? AppError ?? .storage
            }
        }
    }

    private func importPhoto(_ item: PhotosPickerItem) {
        preparingMedia = true
        Task {
            defer {
                preparingMedia = false
                selectedPhoto = nil
            }
            do {
                guard let result = try await item.loadTransferable(type: PickedMedia.self) else {
                    throw AppError.invalidMedia
                }
                draftMedia = result.draft
            } catch {
                self.error = error as? AppError ?? .invalidMedia
            }
        }
    }

    private func importFile(_ result: Result<URL, any Error>) {
        preparingMedia = true
        Task {
            defer { preparingMedia = false }
            do {
                let url = try result.get()
                draftMedia = try await Task.detached(priority: .userInitiated) {
                    try MediaDraft.importDocument(url)
                }.value
            } catch CocoaError.userCancelled {
            } catch {
                self.error = error as? AppError ?? .invalidMedia
            }
        }
    }
}

private struct MessageBubble: View {
    @Environment(\.appPalette) private var palette
    let message: Message
    let claimDisabled: Bool
    let onPreview: (Attachment) -> Void
    let onClaim: (Reward) -> Void

    var body: some View {
        VStack(alignment: message.outgoing ? .trailing : .leading, spacing: 4) {
            VStack(alignment: .leading, spacing: 10) {
                if !message.text.isEmpty { Text(message.text) }
                if let sampleKey = message.sampleKey { Text(LocalizedStringKey(sampleKey)) }
                if let attachment = message.attachment {
                    Button { onPreview(attachment) } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(attachment.kind.label).font(.subheadline.bold())
                                Text(attachment.fileName).font(.caption).lineLimit(1)
                            }
                        } icon: { Image(systemName: attachment.kind.icon) }
                    }
                    .buttonStyle(.bordered)
                }
                if let reward = message.reward {
                    Label("\(reward.points) points", systemImage: "gift").font(.headline)
                    if reward.claimedAt == nil {
                        Button("Claim reward") { onClaim(reward) }
                            .buttonStyle(.borderedProminent)
                            .disabled(claimDisabled)
                    } else {
                        Label("Claimed", systemImage: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(palette.success)
                    }
                }
            }
            .padding(12)
            .background(message.outgoing ? palette.accent.opacity(0.14) : palette.surface,
                        in: RoundedRectangle(cornerRadius: 16))
            Text(message.sentAt, style: .time)
                .font(.caption2)
                .foregroundStyle(palette.secondaryText)
        }
        .padding(message.outgoing ? .leading : .trailing, 28)
        .frame(maxWidth: .infinity, alignment: message.outgoing ? .trailing : .leading)
    }
}
