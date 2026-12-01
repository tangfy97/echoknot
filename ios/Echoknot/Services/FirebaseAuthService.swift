import AuthenticationServices
import CryptoKit
import FirebaseAuth
import Foundation
import UIKit

@MainActor
protocol AppAuthServing: AnyObject {
    var currentSession: AppAccountSession { get }
    /// The current Firebase user's id, anonymous or not.
    var anyUserID: String? { get }
    func startObserving(_ onChange: @escaping @MainActor (AppAccountSession) -> Void)
    func signInWithApple() async throws -> AppAccountSession
    /// For the system Sign in with Apple button: sets scopes and the nonce on its request.
    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest)
    /// For the system Sign in with Apple button: finishes sign-in with what it returned.
    func completeAppleSignIn(_ authorization: ASAuthorization) async throws -> AppAccountSession
    func signOut() throws
    /// Deletes the Apple-linked account: asks Apple to confirm, runs `deleteCloudData` while
    /// still signed in, revokes the Apple token, deletes the Firebase user, then starts a new
    /// anonymous session. Words on the device are untouched.
    func deleteAccount(deleteCloudData: @escaping (String) async throws -> Void) async throws
}

enum FirebaseAuthServiceError: LocalizedError {
    case missingPresentationAnchor
    case invalidAppleCredential
    case invalidIdentityToken
    case missingAuthorizationCode
    case notSignedIn

    var errorDescription: String? {
        switch self {
        case .missingPresentationAnchor:
            return "The sign-in sheet could not be presented."
        case .invalidAppleCredential:
            return "Apple Sign In did not return a usable credential."
        case .invalidIdentityToken:
            return "Apple Sign In returned an invalid identity token."
        case .missingAuthorizationCode:
            return "Apple didn't confirm the request. Try again."
        case .notSignedIn:
            return "Sign in with Apple first."
        }
    }
}

@MainActor
final class FirebaseAuthService: NSObject, AppAuthServing {
    static let shared = FirebaseAuthService()

    private var authStateHandle: AuthStateDidChangeListenerHandle?
    private var observer: (@MainActor (AppAccountSession) -> Void)?
    private var anonymousSignIn: Task<User, Error>?

    /// The signed-in user, creating an anonymous one when there is none. Every device has
    /// a user so the server can count daily AI use; only Apple accounts sync.
    func ensureUser() async throws -> User {
        if let user = Auth.auth().currentUser { return user }
        if let anonymousSignIn { return try await anonymousSignIn.value }
        let task = Task { try await Auth.auth().signInAnonymously().user }
        anonymousSignIn = task
        defer { anonymousSignIn = nil }
        return try await task.value
    }

    func idToken(forceRefresh: Bool) async throws -> String {
        try await ensureUser().getIDTokenResult(forcingRefresh: forceRefresh).token
    }

    var currentSession: AppAccountSession {
        Self.session(from: Auth.auth().currentUser)
    }

    var anyUserID: String? { Auth.auth().currentUser?.uid }

    func startObserving(_ onChange: @escaping @MainActor (AppAccountSession) -> Void) {
        observer = onChange
        authStateHandle.map { Auth.auth().removeStateDidChangeListener($0) }
        authStateHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            guard let self else { return }
            Task { @MainActor in
                self.observer?(Self.session(from: user))
            }
        }
        onChange(currentSession)
    }

    func signInWithApple() async throws -> AppAccountSession {
        let apple = try await requestAppleCredential(scopes: [.fullName, .email])
        return try await signIn(with: apple)
    }

    private var pendingNonce: String?

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        let rawNonce = Self.randomNonceString()
        pendingNonce = rawNonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(rawNonce)
    }

    func completeAppleSignIn(_ authorization: ASAuthorization) async throws -> AppAccountSession {
        guard let rawNonce = pendingNonce else { throw FirebaseAuthServiceError.invalidAppleCredential }
        pendingNonce = nil
        return try await signIn(with: Self.credential(from: authorization, rawNonce: rawNonce))
    }

    private func signIn(with apple: AppleCredential) async throws -> AppAccountSession {
        // Keep the anonymous user's id (and today's AI use) by linking Apple onto it. If this
        // Apple ID already has an account, sign in to that one instead.
        if let user = Auth.auth().currentUser, user.isAnonymous {
            do {
                let result = try await user.link(with: apple.firebaseCredential)
                return Self.session(from: result.user)
            } catch let error as NSError where error.code == AuthErrorCode.credentialAlreadyInUse.rawValue {
                let credential = (error.userInfo[AuthErrorUserInfoUpdatedCredentialKey] as? AuthCredential)
                    ?? apple.firebaseCredential
                let result = try await Auth.auth().signIn(with: credential)
                return Self.session(from: result.user)
            }
        }

        let result = try await Auth.auth().signIn(with: apple.firebaseCredential)
        return Self.session(from: result.user)
    }

    func signOut() throws {
        try Auth.auth().signOut()
        Task { _ = try? await ensureUser() }
    }

    func deleteAccount(deleteCloudData: @escaping (String) async throws -> Void) async throws {
        guard let user = Auth.auth().currentUser, !user.isAnonymous else {
            throw FirebaseAuthServiceError.notSignedIn
        }

        // Apple must confirm: this gives a fresh credential for Firebase's recent-login rule
        // and the authorization code needed to revoke the Apple token.
        let apple = try await requestAppleCredential(scopes: [])
        guard let codeData = apple.appleCredential.authorizationCode,
              let authorizationCode = String(data: codeData, encoding: .utf8) else {
            throw FirebaseAuthServiceError.missingAuthorizationCode
        }

        try await user.reauthenticate(with: apple.firebaseCredential)
        try await deleteCloudData(user.uid)
        try await Auth.auth().revokeToken(withAuthorizationCode: authorizationCode)
        try await user.delete()
        _ = try? await ensureUser()
    }

    private struct AppleCredential {
        let appleCredential: ASAuthorizationAppleIDCredential
        let firebaseCredential: AuthCredential
    }

    private func requestAppleCredential(scopes: [ASAuthorization.Scope]) async throws -> AppleCredential {
        let rawNonce = Self.randomNonceString()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = scopes
        request.nonce = Self.sha256(rawNonce)

        let authorization = try await AppleAuthorizationCoordinator().perform(request: request)
        return try Self.credential(from: authorization, rawNonce: rawNonce)
    }

    private static func credential(from authorization: ASAuthorization, rawNonce: String) throws -> AppleCredential {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            throw FirebaseAuthServiceError.invalidAppleCredential
        }
        guard let identityToken = credential.identityToken,
              let idTokenString = String(data: identityToken, encoding: .utf8) else {
            throw FirebaseAuthServiceError.invalidIdentityToken
        }

        let firebaseCredential = OAuthProvider.appleCredential(
            withIDToken: idTokenString,
            rawNonce: rawNonce,
            fullName: credential.fullName
        )
        return AppleCredential(appleCredential: credential, firebaseCredential: firebaseCredential)
    }

    /// An anonymous user counts as signed out: it exists only to identify the device to the
    /// AI server and never syncs.
    private static func session(from user: User?) -> AppAccountSession {
        guard let user, !user.isAnonymous else { return .signedOut }
        return .signedIn(
            AppAccountProfile(
                userID: user.uid,
                email: user.email,
                displayName: user.displayName,
                isAnonymous: user.isAnonymous
            )
        )
    }

    private static func sha256(_ input: String) -> String {
        let data = Data(input.utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")
        var rng = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in charset.randomElement(using: &rng)! })
    }
}

@MainActor
private final class AppleAuthorizationCoordinator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var continuation: CheckedContinuation<ASAuthorization, Error>?
    private var activeController: ASAuthorizationController?

    func perform(request: ASAuthorizationAppleIDRequest) async throws -> ASAuthorization {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let controller = ASAuthorizationController(authorizationRequests: [request])
            activeController = controller
            controller.delegate = self
            controller.presentationContextProvider = self
            controller.performRequests()
        }
    }

    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        continuation?.resume(returning: authorization)
        continuation = nil
        activeController = nil
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
        activeController = nil
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            .flatMap({ $0.keyWindow })
            ?? ASPresentationAnchor()
    }
}
