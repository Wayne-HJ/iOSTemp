import AuthenticationServices
import CryptoKit
import SwiftUI

enum OAuthChallenge {
    static func random() -> String {
        (UUID().uuidString + UUID().uuidString).replacingOccurrences(of: "-", with: "")
    }

    static func sha256(_ value: String) -> SHA256.Digest {
        SHA256.hash(data: Data(value.utf8))
    }
}

@MainActor
final class GoogleAuthenticationBrowser: UIView, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?
    private var pending: CheckedContinuation<URL, Error>?

    func authorize(startURL: URL) async throws -> (code: String, verifier: String, redirectURI: URL) {
        guard window != nil, let scheme = Bundle.main.object(forInfoDictionaryKey: "AppTempleURLScheme") as? String,
              !scheme.isEmpty, let redirectURI = URL(string: "\(scheme)://auth/google"),
              var start = URLComponents(url: startURL, resolvingAgainstBaseURL: false) else {
            throw AppError.unavailable
        }

        let state = OAuthChallenge.random()
        let verifier = OAuthChallenge.random()
        let challenge = Data(OAuthChallenge.sha256(verifier)).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        start.queryItems = [
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "redirect_uri", value: redirectURI.absoluteString)
        ]
        guard let url = start.url else { throw AppError.invalidResponse }

        defer { session = nil }
        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            pending = continuation
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { [weak self] callback, error in
                let result: Result<URL, Error>
                if let callback { result = .success(callback) }
                else if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                    result = .failure(CancellationError())
                } else {
                    result = .failure(AppError.network)
                }
                Task { @MainActor in self?.finish(result) }
            }
            self.session = session
            session.presentationContextProvider = self
            if !session.start() { finish(.failure(AppError.unavailable)) }
        }
        let code = try Self.exchangeCode(from: callback, redirectURI: redirectURI, state: state)
        return (code, verifier, redirectURI)
    }

    private func finish(_ result: Result<URL, Error>) {
        let continuation = pending
        pending = nil
        continuation?.resume(with: result)
    }

    static func exchangeCode(from callback: URL, redirectURI: URL, state: String) throws -> String {
        guard let response = URLComponents(url: callback, resolvingAgainstBaseURL: false),
              let expected = URLComponents(url: redirectURI, resolvingAgainstBaseURL: false),
              response.scheme == expected.scheme, response.host == expected.host, response.path == expected.path,
              response.user == nil, response.password == nil, response.port == nil, response.fragment == nil,
              let items = response.queryItems else { throw AppError.invalidResponse }
        let states = items.filter { $0.name == "state" }
        let codes = items.filter { $0.name == "code" }
        guard states.count == 1, states.first?.value == state,
              codes.count == 1, let code = codes.first?.value, !code.isEmpty,
              !items.contains(where: { $0.name == "error" }) else { throw AppError.authenticationRequired }
        return code
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        window ?? ASPresentationAnchor()
    }
}

struct GoogleBrowserAnchor: UIViewRepresentable {
    let browser: GoogleAuthenticationBrowser

    func makeUIView(context: Context) -> GoogleAuthenticationBrowser { browser }
    func updateUIView(_ uiView: GoogleAuthenticationBrowser, context: Context) {}
}
