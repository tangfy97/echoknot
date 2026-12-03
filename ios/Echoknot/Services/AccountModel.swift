import AuthenticationServices
import Foundation
import Observation

/// The Apple account, Premium, and whether cloud backup runs.
@MainActor
@Observable
final class AccountModel {
    private(set) var session: AppAccountSession = .signedOut
    private(set) var premium: PremiumAccessState = .checking
    /// Whether this Apple Account can still start the free trial.
    private(set) var isEligibleForTrial = true
    private(set) var isWorking = false
    /// Set when an account action fails; the UI shows it and clears it.
    var errorMessage: String?

    @ObservationIgnored private let auth: AppAuthServing
    @ObservationIgnored private let premiumService: PremiumEntitlementServing
    @ObservationIgnored private let sync: SyncEngine
    @ObservationIgnored private let ai: AIModel
    @ObservationIgnored private var started = false

    init(auth: AppAuthServing, premiumService: PremiumEntitlementServing, sync: SyncEngine, ai: AIModel) {
        self.auth = auth
        self.premiumService = premiumService
        self.sync = sync
        self.ai = ai
        session = auth.currentSession
        premium = premiumService.currentState
        sync.userID = { [weak self] in self?.syncUserID }
        ai.isPremium = { [weak self] in self?.hasPremium ?? false }
    }

    var hasPremium: Bool {
        #if DEBUG
        // Lets a debug build open Premium screens without a purchase, e.g. against a local server.
        if ProcessInfo.processInfo.environment["ECHOKNOT_DEBUG_PREMIUM"] == "1" { return true }
        #endif
        return premium.hasPremiumAccess
    }
    var isSignedIn: Bool { session.isSignedIn }

    /// The one place that decides whether a Premium feature is open.
    func allows(_ feature: PremiumFeature) -> Bool { hasPremium }

    /// Re-reads the subscription, e.g. right after a purchase, so the screen changes at once.
    func refreshPremium() async {
        await premiumService.refresh()
    }

    /// The account to back up to: an Apple account with Premium.
    var syncUserID: String? {
        #if DEBUG
        // Lets a debug build sync without Premium or Apple sign-in, to test sync and rules.
        if ProcessInfo.processInfo.environment["ECHOKNOT_DEBUG_SYNC_ANONYMOUS"] == "1" {
            return auth.anyUserID
        }
        #endif
        guard hasPremium else { return nil }
        return session.userID
    }

    func start() {
        guard !started else { return }
        started = true
        auth.startObserving { [weak self] session in
            guard let self else { return }
            self.session = session
            self.syncChanged()
        }
        premiumService.startObserving { [weak self] state in
            guard let self else { return }
            let tierChanged = state.hasPremiumAccess != self.premium.hasPremiumAccess
            self.premium = state
            self.isEligibleForTrial = self.premiumService.isEligibleForTrial
            if tierChanged { self.ai.refreshQuota() }
            self.syncChanged()
        }
    }

    private func syncChanged() {
        if syncUserID == nil {
            sync.stop()
        } else {
            Task { await sync.syncNow() }
        }
    }

    func signInWithApple() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            session = try await auth.signInWithApple()
            syncChanged()
        } catch {
            report(error)
        }
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        auth.prepareAppleRequest(request)
    }

    /// Finishes sign-in from the system Sign in with Apple button.
    func completeAppleSignIn(_ result: Result<ASAuthorization, Error>) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            session = try await auth.completeAppleSignIn(result.get())
            syncChanged()
        } catch {
            report(error)
        }
    }

    func signOut() {
        do {
            try auth.signOut()
            sync.stop()
        } catch {
            report(error)
        }
    }

    /// Deletes the Apple-linked account and its cloud backup. Knots on this device stay.
    func deleteAccount() async {
        guard isSignedIn, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            sync.stop()
            try await auth.deleteAccount { [sync] userID in
                try await sync.deleteCloudData(userID: userID)
            }
        } catch {
            report(error)
        }
    }

    func restorePurchases() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            premium = try await premiumService.restorePurchases()
            isEligibleForTrial = premiumService.isEligibleForTrial
        } catch {
            report(error)
        }
    }

    private func report(_ error: Error) {
        if let authorizationError = error as? ASAuthorizationError, authorizationError.code == .canceled { return }
        errorMessage = error.localizedDescription
    }
}
