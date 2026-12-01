import Foundation

struct AppAccountProfile: Equatable, Sendable {
    let userID: String
    let email: String?
    let displayName: String?
    let isAnonymous: Bool

    var primaryLabel: String {
        if let displayName, !displayName.isEmpty {
            return displayName
        }
        if let email, !email.isEmpty {
            return email
        }
        return "Apple account"
    }

    var secondaryLabel: String? {
        guard let email, !email.isEmpty, email != primaryLabel else { return nil }
        return email
    }
}

enum AppAccountSession: Equatable, Sendable {
    case signedOut
    case signedIn(AppAccountProfile)

    var profile: AppAccountProfile? {
        switch self {
        case .signedOut:
            return nil
        case let .signedIn(profile):
            return profile
        }
    }

    var userID: String? {
        profile?.userID
    }

    var isSignedIn: Bool {
        userID != nil
    }
}

enum CloudSyncState: Equatable, Sendable {
    case localOnly
    case syncing
    case synced
    case failed(String)

    var message: String? {
        switch self {
        case .localOnly:
            return nil
        case .syncing:
            return "Syncing your backup…"
        case .synced:
            return "Cloud backup is up to date."
        case let .failed(message):
            return message
        }
    }
}
