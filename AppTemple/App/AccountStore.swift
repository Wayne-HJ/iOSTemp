import Foundation
import Observation

@MainActor
@Observable
final class AccountStore {
    let configuration: AppConfiguration
    private let publicClient: APIClient
    private let keychain: AccountSessionKeychain
    @ObservationIgnored private var privateClient: APIClient?
    @ObservationIgnored private var expiration: Task<Void, Never>?
    @ObservationIgnored private var pendingWidgetRoute: OverviewWidgetRoute?

    private(set) var sessionID: UUID?
    private(set) var app: AppStore?
    private(set) var restored = false
    private(set) var isBusy = false
    private(set) var restoreError: AppError?

    init(configuration: AppConfiguration, baseURL: URL) {
        self.configuration = configuration
        publicClient = APIClient(baseURL: baseURL)
        keychain = AccountSessionKeychain(baseURL: baseURL)
    }

    deinit { expiration?.cancel() }

    func restore() {
        guard !restored else { return }
        defer { restored = true }
        do {
            if let session = try keychain.load(), session.isValid {
                activate(session)
                return
            }
            keychain.clear()
        } catch {
            restoreError = .storage
        }
        OverviewWidgetPublisher.clear()
    }

    func signIn(email: String, password: String) async throws {
        let email = try ContactChannel.email.normalized(email)
        try await authenticate {
            do {
                return try await publicClient.decode(AccountSession.self, from: AppAPI.emailSignIn(email: email, password: password))
            } catch AppError.authenticationRequired {
                throw AppError.invalidCredentials
            }
        }
    }

    func register(email: String, password: String, nickname: String) async throws -> Bool {
        let email = try ContactChannel.email.normalized(email)
        guard password.count >= 8 else { throw AppError.shortPassword }
        guard !nickname.trimmed.isEmpty else { throw AppError.missingFields }
        return try await authenticate {
            let response = try await publicClient.decode(EmailRegistrationResponse.self, from:
                AppAPI.emailRegistration(email: email, password: password, nickname: nickname.trimmed))
            if response.requiresEmailVerification == true, response.session == nil { return nil }
            guard let session = response.session, response.requiresEmailVerification != true else {
                throw AppError.invalidResponse
            }
            return session
        }
    }

    func signIn(apple proof: AppleSignInProof) async throws {
        try await authenticate {
            try await publicClient.decode(AccountSession.self, from: AppAPI.appleSignIn(proof))
        }
    }

    func signInWithGoogle(using browser: GoogleAuthenticationBrowser) async throws {
        try await authenticate {
            let startURL = try publicClient.url(for: AppAPI.googleStartPath)
            let exchange = try await browser.authorize(startURL: startURL)
            return try await publicClient.decode(AccountSession.self, from:
                AppAPI.googleExchange(code: exchange.code, verifier: exchange.verifier, redirectURI: exchange.redirectURI))
        }
    }

    func signOut() async throws {
        guard !isBusy, let privateClient, let id = sessionID else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await privateClient.execute(AppAPI.signOut)
        } catch AppError.authenticationRequired where sessionID != id {
            return
        }
        endSession(id: id)
    }

    func openWidget(_ route: OverviewWidgetRoute) {
        if let app { app.openWidget(route) }
        else { pendingWidgetRoute = route }
    }

    @discardableResult
    private func authenticate(_ request: () async throws -> AccountSession?) async throws -> Bool {
        guard !isBusy, app == nil else { throw CancellationError() }
        isBusy = true
        defer { isBusy = false }
        guard let session = try await request() else { return false }
        guard session.isValid else { throw AppError.invalidResponse }
        try keychain.save(session)
        restoreError = nil
        activate(session)
        return true
    }

    private func activate(_ session: AccountSession) {
        let id = UUID()
        sessionID = id
        let client = APIClient(baseURL: publicClient.baseURL, accessToken: { [weak self] in
            guard await self?.sessionID == id else { throw AppError.authenticationRequired }
            if !session.isValid {
                await self?.endSession(id: id)
                throw AppError.authenticationRequired
            }
            return session.accessToken
        }, onUnauthorized: { [weak self] in
            self?.endSession(id: id)
        })
        privateClient = client
        app = AppStore(configuration: configuration, repository: RemoteRepository(client: client))
        if let pendingWidgetRoute {
            self.pendingWidgetRoute = nil
            app?.openWidget(pendingWidgetRoute)
        }
        expiration = Task { [weak self] in
            do {
                while session.isValid {
                    try await Task.sleep(for: .seconds(min(session.expiresAt.timeIntervalSinceNow, 86_400)))
                }
                self?.endSession(id: id)
            } catch {}
        }
    }

    private func endSession(id: UUID) {
        guard sessionID == id else { return }
        sessionID = nil
        expiration?.cancel()
        expiration = nil
        privateClient = nil
        pendingWidgetRoute = nil
        app?.invalidate()
        app = nil
        keychain.clear()
        OverviewWidgetPublisher.clear()
    }
}
