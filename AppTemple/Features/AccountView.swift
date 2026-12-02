import AuthenticationServices
import SwiftUI

struct AccountView: View {
    private enum Field: Hashable { case email, password }
    @Environment(AccountStore.self) private var account
    @Environment(\.appPalette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @State private var email = ""
    @State private var password = ""
    @State private var error: AppError?
    @State private var appleNonce: String?
    @State private var emailVerificationRequested = false
    @State private var googleBrowser = GoogleAuthenticationBrowser()
    @FocusState private var focus: Field?

    var body: some View {
        NavigationStack {
            if account.restored {
                signInForm
            } else {
                ProgressView("Loading")
            }
        }
    }

    private var signInForm: some View {
        Form {
            Section {
                AccountEmailField(email: $email, contentType: .username).focused($focus, equals: .email)
                SecureField("Password", text: $password).textContentType(.password).focused($focus, equals: .password)
                Button("Sign in with email") {
                    Task { await signIn { try await account.signIn(email: email, password: password) } }
                }
                .disabled(email.trimmed.isEmpty || password.isEmpty)
                NavigationLink("Register with email") {
                    RegistrationView(email: $email, verificationRequested: $emailVerificationRequested)
                        .appPageTheme(.registration, inheritsParent: true)
                }
                .disabled(appleNonce != nil)
            }
            .listRowBackground(palette.surface)
            .disabled(account.isBusy || appleNonce != nil)

            Section {
                SignInWithAppleButton(.signIn, onRequest: prepareApple, onCompletion: completeApple)
                    .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                    .frame(height: 46)
                    .accessibilityIdentifier("sign-in-apple")
                Button("Continue with Google") {
                    Task { await signIn { try await account.signInWithGoogle(using: googleBrowser) } }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("sign-in-google")
            }
            .listRowBackground(palette.surface)
            .disabled(account.isBusy || appleNonce != nil)

            if account.isBusy { ProgressView("Signing in…").listRowBackground(palette.surface) }
            if emailVerificationRequested {
                Text("Check your email to verify your account, then sign in.").listRowBackground(palette.surface)
            }
            if let error = error ?? account.restoreError {
                Text(error.label).foregroundStyle(palette.danger).listRowBackground(palette.surface)
            }
        }
        .background { GoogleBrowserAnchor(browser: googleBrowser).allowsHitTesting(false) }
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .centeredContent(maximumWidth: AppLayout.formWidth)
        .navigationTitle("Sign in")
        .appBarAppearance(palette.navigationBar, for: .navigationBar)
    }

    private func signIn(_ request: () async throws -> Void) async {
        focus = nil
        error = nil
        do { try await request() }
        catch is CancellationError {}
        catch { self.error = error as? AppError ?? .server }
    }

    private func prepareApple(_ request: ASAuthorizationAppleIDRequest) {
        error = nil
        let nonce = OAuthChallenge.random()
        appleNonce = nonce
        request.state = nonce
        request.nonce = OAuthChallenge.sha256(nonce).map { String(format: "%02x", $0) }.joined()
        request.requestedScopes = [.fullName, .email]
    }

    private func completeApple(_ result: Result<ASAuthorization, Error>) {
        let nonce = appleNonce
        appleNonce = nil
        Task {
            await signIn {
                let authorization: ASAuthorization
                do { authorization = try result.get() }
                catch let error as ASAuthorizationError where error.code == .canceled { throw CancellationError() }
                guard let nonce, let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                      credential.state == nonce,
                      let identityToken = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }),
                      let code = credential.authorizationCode.flatMap({ String(data: $0, encoding: .utf8) }) else {
                    throw AppError.authenticationRequired
                }
                try await account.signIn(apple: .init(identityToken: identityToken, authorizationCode: code, nonce: nonce,
                                                      givenName: credential.fullName?.givenName, familyName: credential.fullName?.familyName))
            }
        }
    }
}

private struct RegistrationView: View {
    private enum Field: Hashable { case email, nickname, password, confirmation }
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @Binding var email: String
    @Binding var verificationRequested: Bool
    @State private var nickname = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var error: AppError?
    @FocusState private var focus: Field?

    var body: some View {
        Form {
            Section {
                AccountEmailField(email: $email, contentType: .emailAddress).focused($focus, equals: .email)
                TextField("Nickname", text: $nickname).textContentType(.nickname).focused($focus, equals: .nickname)
                SecureField("New password", text: $password).textContentType(.newPassword).focused($focus, equals: .password)
                SecureField("Confirm new password", text: $confirmation).textContentType(.newPassword).focused($focus, equals: .confirmation)
                Button("Create account") { Task { await register() } }
                    .disabled(email.trimmed.isEmpty || nickname.trimmed.isEmpty || password.isEmpty || confirmation.isEmpty)
            } footer: {
                Text("Use at least 8 characters for the new password.")
            }
            .listRowBackground(palette.surface)
            .disabled(account.isBusy)
            if account.isBusy { ProgressView("Creating account…").listRowBackground(palette.surface) }
            if let error { Text(error.label).foregroundStyle(palette.danger).listRowBackground(palette.surface) }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .centeredContent(maximumWidth: AppLayout.formWidth)
        .navigationTitle("Register with email")
    }

    private func register() async {
        focus = nil
        error = nil
        do {
            guard password == confirmation else { throw AppError.mismatchedPassword }
            let signedIn = try await account.register(email: email, password: password, nickname: nickname)
            if !signedIn {
                verificationRequested = true
                dismiss()
            }
        } catch is CancellationError {
        } catch {
            self.error = error as? AppError ?? .server
        }
    }
}

private struct AccountEmailField: View {
    @Binding var email: String
    let contentType: UITextContentType

    var body: some View {
        TextField("Email address", text: $email)
            .textContentType(contentType)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}
