import Foundation
import Security

enum AppAction {
    case updateProfile(nickname: String, bio: String)
    case setAvatar(MediaDraft?)
    case setLanguage(AppLanguage)
    case bind(ContactChannel, value: String, code: String)
    case changePassword(current: String, new: String)
    case saveAddress(Address)
    case deleteAddress(UUID)
    case addRecord(title: String, note: String)
    case markRead(UUID)
    case send(to: UUID, text: String, media: MediaDraft?)
    case claim(thread: UUID, reward: UUID)
    case simulateIncoming(UUID)
}

struct AppSnapshot: Codable {
    let data: AppData
    let revision: Int
}

@MainActor
protocol AppRepository {
    var demoPasswordHint: String? { get }
    func load() async throws -> AppSnapshot
    func requestVerification(_ channel: ContactChannel, value: String) async throws -> String?
    func perform(_ action: AppAction) async throws -> AppSnapshot
    func updates() -> AsyncStream<AppSnapshot>
    func mediaURL(for attachment: Attachment) async throws -> URL
}

extension AppRepository {
    var demoPasswordHint: String? { nil }
    func updates() -> AsyncStream<AppSnapshot> { AsyncStream { $0.finish() } }
}

@MainActor
final class LocalRepository: AppRepository {
    enum Mode { case offline, demo }

    private let mode: Mode
    private let directory: URL
    private let keychainService: String
    private var data: AppData?
    private var revision = 0
    private var pendingBindings: [ContactChannel: (value: String, expiration: Date)] = [:]
    private let verificationCode = "123456"

    var demoPasswordHint: String? { mode == .demo ? "Demo123456" : nil }

    init(
        mode: Mode,
        directory: URL = URL.applicationSupportDirectory.appending(path: "AppTemple", directoryHint: .isDirectory),
        keychainService: String = "\(Bundle.main.bundleIdentifier ?? "com.apptemple.template").demo"
    ) {
        self.mode = mode
        self.directory = mode == .offline ? directory.appending(path: "Offline", directoryHint: .isDirectory) : directory
        self.keychainService = keychainService
    }

    func load() async throws -> AppSnapshot {
        snapshot(try loadData())
    }

    func requestVerification(_ channel: ContactChannel, value: String) async throws -> String? {
        guard mode == .demo else { throw AppError.unavailable }
        let value = try channel.normalized(value)
        pendingBindings[channel] = (value, .now.addingTimeInterval(600))
        return verificationCode
    }

    func perform(_ action: AppAction) async throws -> AppSnapshot {
        var updated = try loadData()
        switch action {
        case let .updateProfile(nickname, bio):
            guard !nickname.trimmed.isEmpty else { throw AppError.missingFields }
            updated.profile.nickname = nickname.trimmed
            updated.profile.bio = bio.trimmed
        case let .setAvatar(draft):
            if let draft, draft.kind != .image { throw AppError.invalidMedia }
            let previous = updated.profile.avatar
            let replacement = try draft.map(storeMedia)
            updated.profile.avatar = replacement
            do {
                try persist(updated)
            } catch {
                if let replacement { try? FileManager.default.removeItem(at: attachmentPath(replacement)) }
                throw error
            }
            if let previous { try? FileManager.default.removeItem(at: attachmentPath(previous)) }
            return snapshot(updated)
        case let .setLanguage(language):
            updated.profile.language = language
        case let .bind(channel, value, code):
            guard mode == .demo else { throw AppError.unavailable }
            let value = try channel.normalized(value)
            guard let pending = pendingBindings[channel], pending.value == value,
                  pending.expiration > .now, code.trimmed == verificationCode else {
                throw AppError.invalidCode
            }
            switch channel {
            case .phone: updated.profile.phone = value
            case .email: updated.profile.email = value
            }
            try persist(updated)
            pendingBindings[channel] = nil
            return snapshot(updated)
        case let .changePassword(current, new):
            guard mode == .demo else { throw AppError.unavailable }
            try changeDemoPassword(current: current, new: new)
            return snapshot(updated)
        case .saveAddress(var address):
            address.recipient = address.recipient.trimmed
            address.street = address.street.trimmed
            address.locality = address.locality.trimmed
            address.postalCode = address.postalCode.trimmed
            address.country = address.country.trimmed
            guard [address.recipient, address.street, address.locality, address.country]
                .allSatisfy({ !$0.isEmpty }) else { throw AppError.missingFields }
            address.phone = try ContactChannel.phone.normalized(address.phone)
            if let index = updated.addresses.firstIndex(where: { $0.id == address.id }) {
                updated.addresses[index] = address
            } else {
                updated.addresses.append(address)
            }
            if address.isDefault {
                for index in updated.addresses.indices {
                    updated.addresses[index].isDefault = updated.addresses[index].id == address.id
                }
            }
            ensureDefaultAddress(in: &updated)
        case let .deleteAddress(id):
            updated.addresses.removeAll { $0.id == id }
            ensureDefaultAddress(in: &updated)
        case let .addRecord(title, note):
            guard !title.trimmed.isEmpty else { throw AppError.missingFields }
            updated.records.insert(DashboardRecord(title: title.trimmed, note: note.trimmed), at: 0)
        case let .markRead(id):
            let index = try threadIndex(id, in: updated)
            guard updated.threads[index].unreadCount > 0 else { return snapshot(updated) }
            updated.threads[index].lastReadAt = updated.threads[index].updatedAt
        case let .send(id, text, media):
            let index = try threadIndex(id, in: updated)
            guard updated.threads[index].kind != .system else { throw AppError.unavailable }
            let text = text.trimmed
            guard !text.isEmpty || media != nil else { throw AppError.emptyMessage }
            let attachment = try media.map(storeMedia)
            updated.threads[index].messages.append(Message(outgoing: true, text: text, attachment: attachment))
            do {
                try persist(updated)
            } catch {
                if let attachment {
                    try? FileManager.default.removeItem(at: attachmentPath(attachment))
                }
                throw error
            }
            return snapshot(updated)
        case let .claim(threadID, rewardID):
            let index = try threadIndex(threadID, in: updated)
            guard updated.threads[index].kind == .system,
                  let messageIndex = updated.threads[index].messages.firstIndex(where: { $0.reward?.id == rewardID }) else {
                throw AppError.unavailable
            }
            guard updated.threads[index].messages[messageIndex].reward?.claimedAt == nil else {
                return snapshot(updated)
            }
            updated.threads[index].messages[messageIndex].reward?.claimedAt = .now
        case let .simulateIncoming(id):
            guard mode == .demo else { throw AppError.unavailable }
            let index = try threadIndex(id, in: updated)
            guard updated.threads[index].kind != .system else { throw AppError.unavailable }
            let attachment = updated.threads[index].messages.last { $0.outgoing && $0.attachment != nil }?.attachment
            updated.threads[index].messages.append(
                Message(outgoing: false, sampleKey: "demo.message.received", attachment: attachment)
            )
        }
        try persist(updated)
        return snapshot(updated)
    }

    func mediaURL(for attachment: Attachment) async throws -> URL {
        let url = attachmentPath(attachment)
        guard FileManager.default.fileExists(atPath: url.path) else { throw AppError.invalidMedia }
        return url
    }

    private var dataPath: URL { directory.appending(path: "app-data.json") }
    private var mediaDirectory: URL { directory.appending(path: "Media", directoryHint: .isDirectory) }

    private func snapshot(_ data: AppData) -> AppSnapshot {
        AppSnapshot(data: data, revision: revision)
    }

    private func loadData() throws -> AppData {
        if let data { return data }
        do {
            let contents = try Data(contentsOf: dataPath)
            let decoded = try JSONDecoder().decode(AppData.self, from: contents)
            data = decoded
            return decoded
        } catch CocoaError.fileReadNoSuchFile {
            let seeded = mode == .demo ? AppData.demo() : AppData(profile: Profile(nickname: ""), threads: [])
            try persist(seeded)
            return seeded
        } catch {
            throw AppError.storage
        }
    }

    private func persist(_ value: AppData) throws {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: dataPath, options: .atomic)
            data = value
            revision += 1
        } catch {
            throw AppError.storage
        }
    }

    private func threadIndex(_ id: UUID, in data: AppData) throws -> Int {
        guard let index = data.threads.firstIndex(where: { $0.id == id }) else {
            throw AppError.unavailable
        }
        return index
    }

    private func ensureDefaultAddress(in data: inout AppData) {
        if !data.addresses.contains(where: \.isDefault), !data.addresses.isEmpty {
            data.addresses[0].isDefault = true
        }
    }

    private func attachmentPath(_ attachment: Attachment) -> URL {
        mediaDirectory.appending(path: attachment.storageName)
    }

    private func storeMedia(_ file: MediaDraft) throws -> Attachment {
        let attachment = Attachment(kind: file.kind, fileName: file.fileName)
        do {
            try FileManager.default.createDirectory(at: mediaDirectory, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: file.url, to: attachmentPath(attachment))
            return attachment
        } catch {
            throw AppError.storage
        }
    }

    private func changeDemoPassword(current: String, new: String) throws {
        guard new.count >= 8 else { throw AppError.shortPassword }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: "demo-password"
        ]
        var readQuery = query
        readQuery[kSecReturnData as String] = true
        var item: CFTypeRef?
        let readStatus = SecItemCopyMatching(readQuery as CFDictionary, &item)
        let password: String?
        switch readStatus {
        case errSecSuccess:
            password = (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
        case errSecItemNotFound:
            password = demoPasswordHint
        default:
            throw AppError.storage
        }
        guard current == password else { throw AppError.incorrectPassword }

        let value = [kSecValueData as String: Data(new.utf8)]
        let status: OSStatus
        if readStatus == errSecItemNotFound {
            var addQuery = query.merging(value) { existing, _ in existing }
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(addQuery as CFDictionary, nil)
        } else {
            status = SecItemUpdate(query as CFDictionary, value as CFDictionary)
        }
        guard status == errSecSuccess else { throw AppError.storage }
    }
}
