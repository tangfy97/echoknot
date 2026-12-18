import Foundation

/// The App Store subscription. Product ids are not secrets and must match App Store Connect,
/// `Echoknot.storekit` and the server (tang-spark.no netlify/echoknot/entitlement.mjs).
enum PremiumProducts {
    static let groupID = "22075200"
    static let yearly = "com.tangspark.echoknot.premium.yearly"
    static let monthly = "com.tangspark.echoknot.premium.monthly"
    /// Yearly first: it is the plan the paywall offers first.
    static let all = [yearly, monthly]
}

/// What Premium adds. Each feature belongs to one page of the paywall.
enum PremiumFeature: String, CaseIterable, Identifiable, Sendable {
    /// Natural voices: words and stories read by a person-like voice, with each word marked.
    /// Listening in the device's own voice is free.
    case listen
    /// Grammar, phrases and origin beyond the free daily few.
    case fullEntries
    /// More stories a day.
    case moreStories
    /// Recall practice after a story: the learner's words in new sentences, to fill in.
    case practice
    /// The learner's own sentence with a word, checked and corrected.
    case sentenceCheck
    /// Backup and sync with Sign in with Apple.
    case backup
    /// Words exported as an Anki deck file.
    case ankiExport

    var id: String { rawValue }

    var page: PremiumPage {
        switch self {
        case .listen: .listen
        case .fullEntries, .moreStories: .deeper
        case .practice, .sentenceCheck: .practice
        case .backup, .ankiExport: .keep
        }
    }
}

/// The paywall's pages, one picture each.
enum PremiumPage: String, CaseIterable, Identifiable, Sendable {
    case listen, deeper, practice, keep
    var id: String { rawValue }
}

enum PremiumAccessState: Equatable, Sendable {
    case checking
    case unavailable(String)
    case freeTier
    case premium
    case error(String)

    var hasPremiumAccess: Bool {
        if case .premium = self {
            return true
        }
        return false
    }
}

/// What the server needs to apply Premium limits: the latest transaction and, during a billing
/// grace period, the renewal info that shows the subscription is still in grace.
struct PremiumProof: Equatable, Sendable {
    let transaction: String
    let renewal: String?
}
