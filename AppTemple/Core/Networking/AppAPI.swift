import Foundation

enum AppAPI {
    static let snapshot = APIRequest(method: .get, path: ["v1", "app", "snapshot"])
    static let signOut = APIRequest(method: .delete, path: ["v1", "auth", "session"])

    static func emailSignIn(email: String, password: String) throws -> APIRequest {
        try json(.post, ["v1", "auth", "email", "login"], ["email": email, "password": password])
    }

    static func emailRegistration(email: String, password: String, nickname: String) throws -> APIRequest {
        try json(.post, ["v1", "auth", "email", "register"],
                 ["email": email, "password": password, "nickname": nickname])
    }

    static func appleSignIn(_ proof: AppleSignInProof) throws -> APIRequest {
        try json(.post, ["v1", "auth", "apple"], proof)
    }

    static let googleStartPath = ["v1", "auth", "google", "start"]

    static func googleExchange(code: String, verifier: String, redirectURI: URL) throws -> APIRequest {
        try json(.post, ["v1", "auth", "google", "exchange"],
                 ["code": code, "codeVerifier": verifier, "redirectURI": redirectURI.absoluteString])
    }

    static func verification(_ channel: ContactChannel, value: String) throws -> APIRequest {
        try json(.post, ["v1", "account", "verification-codes"], [
            "channel": channel.rawValue,
            "value": channel.normalized(value)
        ])
    }

    static func mutation(_ action: AppAction) throws -> APIRequest {
        switch action {
        case let .updateProfile(nickname, bio):
            try json(.patch, ["v1", "profile"], ["nickname": nickname.trimmed, "bio": bio.trimmed])
        case let .setAvatar(draft):
            try avatar(draft)
        case let .setLanguage(language):
            try json(.patch, ["v1", "profile", "language"], ["language": language.rawValue])
        case let .bind(channel, value, code):
            try json(.put, ["v1", "profile", "contacts", channel.rawValue], [
                "value": channel.normalized(value),
                "code": code.trimmed
            ])
        case let .changePassword(current, new):
            try json(.put, ["v1", "account", "password"], ["currentPassword": current, "newPassword": new])
        case let .saveAddress(address):
            try json(.put, addressPath(address.id), address)
        case let .deleteAddress(id):
            APIRequest(method: .delete, path: addressPath(id))
        case let .addRecord(title, note):
            try json(.post, ["v1", "dashboard", "records"], ["title": title.trimmed, "note": note.trimmed])
        case let .markRead(id):
            APIRequest(method: .put, path: threadPath(id) + ["read"])
        case let .send(id, text, attachment):
            try message(in: id, text: text.trimmed, attachment: attachment)
        case let .claim(threadID, rewardID):
            APIRequest(method: .post, path: threadPath(threadID) + ["rewards", rewardID.uuidString, "claim"])
        case .simulateIncoming:
            throw AppError.unavailable
        }
    }

    static func media(_ attachment: Attachment) -> APIRequest {
        APIRequest(method: .get, path: ["v1", "media", attachment.id.uuidString])
    }

    private static func addressPath(_ id: UUID) -> [String] { ["v1", "addresses", id.uuidString] }

    private static func threadPath(_ id: UUID) -> [String] { ["v1", "threads", id.uuidString] }

    private static func json(_ method: APIRequest.Method, _ path: [String], _ body: some Encodable) throws -> APIRequest {
        APIRequest(method: method, path: path, body: .json(try JSONEncoder().encode(body)))
    }

    private static func avatar(_ draft: MediaDraft?) throws -> APIRequest {
        let path = ["v1", "profile", "avatar"]
        guard let draft else { return APIRequest(method: .delete, path: path) }
        guard draft.kind == .image else { throw AppError.invalidMedia }
        return APIRequest(method: .put, path: path, body: .multipart(fields: [:], attachment: draft))
    }

    private static func message(in id: UUID, text: String, attachment: MediaDraft?) throws -> APIRequest {
        let path = threadPath(id) + ["messages"]
        guard let attachment else {
            return try json(.post, path, ["text": text])
        }
        return APIRequest(method: .post, path: path, body: .multipart(fields: [
            "text": text,
            "attachmentKind": attachment.kind.rawValue,
            "fileName": attachment.fileName
        ], attachment: attachment))
    }
}
