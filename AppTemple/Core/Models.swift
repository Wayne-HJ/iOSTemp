import Foundation

enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    var id: String { rawValue }
    var name: String { self == .english ? "English" : "简体中文" }

    static var deviceDefault: Self {
        Locale.preferredLanguages.first?.hasPrefix("zh") == true ? .simplifiedChinese : .english
    }
}

struct Profile: Codable {
    var nickname: String
    var bio = ""
    var phone: String?
    var email: String?
    var avatar: Attachment?
    var language = AppLanguage.deviceDefault
}

struct Address: Codable, Identifiable {
    var id = UUID()
    var recipient = ""
    var phone = ""
    var street = ""
    var locality = ""
    var postalCode = ""
    var country = ""
    var isDefault = false
}

struct DashboardRecord: Codable, Identifiable {
    var id = UUID()
    var title: String
    var note: String
    var createdAt = Date()
}

enum ThreadKind: String, Codable {
    case user, system, support

    var icon: String {
        switch self {
        case .user: "person.crop.circle"
        case .system: "bell"
        case .support: "headphones"
        }
    }
}

enum MediaKind: String, Codable {
    case image, audio, video

    var icon: String {
        switch self {
        case .image: "photo"
        case .audio: "waveform"
        case .video: "film"
        }
    }
}

struct Attachment: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: MediaKind
    var fileName: String

    var storageName: String {
        "\(id.uuidString).\((fileName as NSString).pathExtension)"
    }
}

struct Reward: Codable, Identifiable {
    var id = UUID()
    var points: Int
    var claimedAt: Date?
}

struct Message: Codable, Identifiable {
    var id = UUID()
    var outgoing: Bool
    var text = ""
    var sampleKey: String?
    var attachment: Attachment?
    var reward: Reward?
    var sentAt = Date()
}

struct MessageThread: Codable, Identifiable {
    var id = UUID()
    var kind: ThreadKind
    var name: String
    var messages: [Message]
    var lastReadAt: Date?

    var updatedAt: Date { messages.last?.sentAt ?? .distantPast }

    var unreadCount: Int {
        messages.filter { !$0.outgoing && $0.sentAt > (lastReadAt ?? .distantPast) }.count
    }

}

struct AppData: Codable {
    var profile: Profile
    var addresses: [Address] = []
    var records: [DashboardRecord] = []
    var threads: [MessageThread]

    var unreadCount: Int { threads.reduce(0) { $0 + $1.unreadCount } }

    var pendingRewards: Int {
        threads.lazy.flatMap(\.messages).compactMap(\.reward).filter { $0.claimedAt == nil }.count
    }

    static func demo(now: Date = .now) -> Self {
        Self(profile: Profile(nickname: "Alex Chen"), threads: [
            MessageThread(kind: .user, name: "Taylor Lin", messages: [
                Message(outgoing: false, sampleKey: "demo.message.user", sentAt: now.addingTimeInterval(-60))
            ]),
            MessageThread(kind: .system, name: "", messages: [
                Message(outgoing: false, sampleKey: "demo.message.reward",
                        reward: Reward(points: 100), sentAt: now.addingTimeInterval(-120))
            ]),
            MessageThread(kind: .support, name: "", messages: [
                Message(outgoing: false, sampleKey: "demo.message.support", sentAt: now.addingTimeInterval(-180))
            ], lastReadAt: now)
        ])
    }
}

enum ContactChannel: String {
    case phone, email

    func normalized(_ value: String) throws -> String {
        let value = value.trimmed
        switch self {
        case .phone:
            let number = value.filter { !" ()-".contains($0) }
            guard number.range(of: #"^\+?[0-9]{7,15}$"#, options: .regularExpression) != nil else {
                throw AppError.invalidPhone
            }
            return number
        case .email:
            guard value.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil else {
                throw AppError.invalidEmail
            }
            return value
        }
    }
}

enum AppError: String, Error {
    case missingFields, invalidPhone, invalidEmail, invalidCode, shortPassword, mismatchedPassword
    case incorrectPassword, unavailable, invalidMedia, mediaTooLarge, emptyMessage
    case recordingDenied, recordingFailed, storage
    case authenticationRequired, network, invalidResponse, server
    case invalidCredentials, emailInUse
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
