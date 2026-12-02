import SwiftUI

struct MessagesPage: View {
    @Environment(AppStore.self) private var store
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        @Bindable var store = store
        NavigationSplitView(columnVisibility: $columnVisibility, preferredCompactColumn: $store.messageColumn) {
            InboxView(selection: $store.selectedMessageID)
                .navigationSplitViewColumnWidth(min: 260, ideal: 320, max: 400)
                .appPageTheme(.inbox)
        } detail: {
            if let id = store.selectedMessageID {
                ConversationView(threadID: id)
                    .id(id)
                    .appPageTheme(.conversation)
            } else {
                ContentUnavailableView("Select a conversation", systemImage: "bubble.left.and.bubble.right")
                    .appPageTheme(.conversation)
            }
        }
        .navigationSplitViewStyle(.balanced)
    }
}

struct InboxView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appPalette) private var palette
    @State private var error: AppError?
    @Binding var selection: UUID?

    var body: some View {
        let threads = (store.data?.threads ?? []).sorted { $0.updatedAt > $1.updatedAt }
        ItemList(items: threads, selection: $selection) { thread in
            NavigationLink(value: thread.id) {
                HStack(spacing: 12) {
                    Image(systemName: thread.kind.icon)
                        .font(.title3)
                        .foregroundStyle(.tint)
                        .frame(width: 44, height: 44)
                        .background(.tint.opacity(0.12), in: Circle())
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        thread.title.font(.headline)
                        if let message = thread.messages.last {
                            MessageSummary(message: message)
                                .font(.subheadline)
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 6)
                    if thread.unreadCount > 0 {
                        Text(thread.unreadCount, format: .number)
                            .font(.caption.bold())
                            .foregroundStyle(palette.onAccent)
                            .padding(6)
                            .background(palette.accent, in: Capsule())
                            .accessibilityLabel("\(thread.unreadCount) unread")
                    }
                }
                .padding(.vertical, 4)
            }
        } emptyState: {
            ContentUnavailableView("No messages", systemImage: "bubble.left.and.bubble.right")
        }
        .refreshable {
            do { try await store.refresh() }
            catch is CancellationError {}
            catch { self.error = error as? AppError ?? .network }
        }
        .appErrorAlert($error)
        .navigationTitle("Messages")
    }
}

extension MessageThread {
    var title: Text {
        switch kind {
        case .user: Text(name)
        case .system: Text("System messages")
        case .support: Text("Customer support")
        }
    }
}

private struct MessageSummary: View {
    let message: Message

    var body: some View {
        if !message.text.isEmpty {
            Text(message.text)
        } else if let sampleKey = message.sampleKey {
            Text(LocalizedStringKey(sampleKey))
        } else if let attachment = message.attachment {
            Text(attachment.kind.label)
        }
    }
}
