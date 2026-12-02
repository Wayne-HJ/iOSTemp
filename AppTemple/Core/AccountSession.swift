import Foundation
import Security

struct AccountSession: Codable {
    let accessToken: String
    let expiresAt: Date

    var isValid: Bool {
        expiresAt > .now && !accessToken.isEmpty && !accessToken.contains(where: \.isWhitespace)
    }
}

struct AppleSignInProof: Encodable {
    let identityToken: String
    let authorizationCode: String
    let nonce: String
    let givenName: String?
    let familyName: String?
}

struct EmailRegistrationResponse: Decodable {
    let session: AccountSession?
    let requiresEmailVerification: Bool?
}

struct AccountSessionKeychain {
    let baseURL: URL

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "\(Bundle.main.bundleIdentifier ?? "com.apptemple.template").backend-auth",
            kSecAttrAccount as String: baseURL.absoluteString
        ]
    }

    func load() throws -> AccountSession? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw AppError.storage }
        return try JSONDecoder().decode(AccountSession.self, from: data)
    }

    func save(_ session: AccountSession) throws {
        let value: [String: Any] = [
            kSecValueData as String: try JSONEncoder().encode(session),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let request = query.merging(value) { _, new in new }
        let inserted = SecItemAdd(request as CFDictionary, nil)
        let status = inserted == errSecDuplicateItem ? SecItemUpdate(query as CFDictionary, value as CFDictionary) : inserted
        guard status == errSecSuccess else { throw AppError.storage }
    }

    func clear() {
        SecItemDelete(query as CFDictionary)
    }
}
