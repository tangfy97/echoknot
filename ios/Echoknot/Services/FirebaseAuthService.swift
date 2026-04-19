import AuthenticationServices
import CryptoKit
import FirebaseAuth
import Foundation
import UIKit

@MainActor
protocol AppAuthServing: AnyObject {
    var currentSession: AppAccountSession { get }
    func startObserving(_ onChange: @escaping @MainActor (AppAccountSession) -> Void)
    func signInWithApple() async throws -> AppAccountSession
    func signOut() throws
}

enum FirebaseAuthServiceError: LocalizedError {
    case missingPresentationAnchor
    case invalidAppleCredential
    case invalidIdentityToken

    var errorDescription: String? {
        switch self {
        case .missingPresentationAnchor:
            return "The sign-in sheet could not be presented."
        case .invalidAppleCredential:
            return "Apple Sign In did not return a usable credential."
        case .invalidIdentityToken:
            return "Apple Sign In returned an invalid identity token."
        }
    }
}

@MainActor
final class FirebaseAuthService: NSObject, AppAuthServing {
    static let shared = FirebaseAuthService()

    private var authStateHandle: AuthStateDidChangeListenerHandle?
    private var observer: (@MainActor (AppAccountSession) -> Void)?

    var currentSession: AppAccountSession {
        Self.session(from: Auth.auth().currentUser)
    }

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
        let rawNonce = Self.randomNonceString()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(rawNonce)

        let authorization = try await AppleAuthorizationCoordinator().perform(request: request)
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
        let result = try await Auth.auth().signIn(with: firebaseCredential)
        return Self.session(from: result.user)
    }

    func signOut() throws {
        try Auth.auth().signOut()
    }

    private static func session(from user: User?) -> AppAccountSession {
        guard let user else { return .signedOut }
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
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remainingLength = length

        while remainingLength > 0 {
            var randomBytes = [UInt8](repeating: 0, count: 16)
            let status = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
            if status != errSecSuccess {
                fatalError("Unable to generate nonce. SecRandomCopyBytes failed with OSStatus \(status)")
            }

            randomBytes.forEach { byte in
                guard remainingLength > 0 else { return }
                if byte < charset.count {
                    result.append(charset[Int(byte)])
                    remainingLength -= 1
                }
            }
        }

        return result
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
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
              let window = scene.windows.first(where: \.isKeyWindow) ?? scene.windows.first else {
            return ASPresentationAnchor()
        }
        return window
    }
}
