import Foundation

@MainActor
final class RemoteRepository: AppRepository {
    private let client: APIClient
    private let mediaDirectory = URL.temporaryDirectory
        .appending(component: UUID().uuidString, directoryHint: .isDirectory)

    init(client: APIClient) {
        self.client = client
    }

    deinit {
        try? FileManager.default.removeItem(at: mediaDirectory)
    }

    func load() async throws -> AppSnapshot {
        try await client.decode(AppSnapshot.self, from: AppAPI.snapshot)
    }

    func requestVerification(_ channel: ContactChannel, value: String) async throws -> String? {
        try await client.execute(AppAPI.verification(channel, value: value))
        return nil
    }

    func perform(_ action: AppAction) async throws -> AppSnapshot {
        try await client.decode(AppSnapshot.self, from: AppAPI.mutation(action))
    }

    func mediaURL(for attachment: Attachment) async throws -> URL {
        let file = mediaDirectory.appending(component: attachment.storageName)
        if !FileManager.default.fileExists(atPath: file.path) {
            try await client.download(AppAPI.media(attachment), to: file)
        }
        return file
    }
}
