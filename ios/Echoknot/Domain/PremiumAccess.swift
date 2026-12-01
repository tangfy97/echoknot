import Foundation

struct PremiumProductInfo: Equatable, Sendable {
    let id: String
    let displayName: String
    let displayPrice: String
}

enum PremiumAccessState: Equatable, Sendable {
    case checking
    case unavailable(String)
    case freeTier(PremiumProductInfo?)
    case premium(PremiumProductInfo?)
    case error(String)

    var hasPremiumAccess: Bool {
        if case .premium = self {
            return true
        }
        return false
    }

    var productInfo: PremiumProductInfo? {
        switch self {
        case let .freeTier(info), let .premium(info):
            return info
        case .checking, .unavailable, .error:
            return nil
        }
    }
}
