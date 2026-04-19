import Foundation
import StoreKit
import UIKit

@MainActor
protocol PremiumEntitlementServing: AnyObject {
    var currentState: PremiumAccessState { get }
    var hasInviteCodePath: Bool { get }
    func startObserving(_ onChange: @escaping @MainActor (PremiumAccessState) -> Void)
    func purchasePremium() async throws -> PremiumAccessState
    func restorePurchases() async throws -> PremiumAccessState
    func presentOfferCodeRedemptionSheet()
    @discardableResult func redeemInviteCode(_ code: String) -> Bool
}

enum PremiumEntitlementError: LocalizedError {
    case missingProductID
    case productNotFound
    case purchasePending
    case purchaseCancelled
    case transactionUnverified

    var errorDescription: String? {
        switch self {
        case .missingProductID:
            return "Premium backup is not configured in this build yet. The app will continue in local-only mode."
        case .productNotFound:
            return "Premium purchase options could not be loaded right now."
        case .purchasePending:
            return "Premium purchase is pending approval."
        case .purchaseCancelled:
            return "Purchase was cancelled."
        case .transactionUnverified:
            return "Premium purchase verification failed."
        }
    }
}

@MainActor
final class PremiumEntitlementService: PremiumEntitlementServing {
    static let shared = PremiumEntitlementService()

    private static let redeemedInviteCodeKey = "com.echoknot.premiumRedeemedInviteCode"

    private let productID: String?
    private let configuredInviteCode: String?
    private var cachedProduct: Product?
    private var observer: (@MainActor (PremiumAccessState) -> Void)?
    private var updatesTask: Task<Void, Never>?
    private(set) var currentState: PremiumAccessState = .checking

    /// True when an invite-code redemption path is available (no IAP product needed).
    var hasInviteCodePath: Bool { configuredInviteCode != nil }

    init(
        productID: String? = Bundle.main.object(forInfoDictionaryKey: "PREMIUM_SUBSCRIPTION_PRODUCT_ID") as? String,
        inviteCode: String? = Bundle.main.object(forInfoDictionaryKey: "PREMIUM_INVITE_CODE") as? String
    ) {
        let trimmedProduct = productID?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.productID = trimmedProduct?.isEmpty == false ? trimmedProduct : nil

        let trimmedInvite = inviteCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.configuredInviteCode = trimmedInvite?.isEmpty == false ? trimmedInvite : nil

        // Restore invite-based premium from a previous launch.
        if self.productID == nil, let saved = Self.savedRedeemedCode(), saved == self.configuredInviteCode {
            currentState = .premium(nil)
        } else if self.productID == nil {
            currentState = .unavailable(PremiumEntitlementError.missingProductID.localizedDescription)
        }
    }

    func startObserving(_ onChange: @escaping @MainActor (PremiumAccessState) -> Void) {
        observer = onChange
        observer?(currentState)

        // Only listen for StoreKit updates when a real product is configured.
        guard productID != nil else { return }

        updatesTask?.cancel()
        updatesTask = Task { [weak self] in
            guard let self else { return }
            await self.refreshState()
            for await update in Transaction.updates {
                switch update {
                case let .verified(transaction):
                    await transaction.finish()
                case .unverified:
                    break
                }
                await self.refreshState()
            }
        }
    }

    func purchasePremium() async throws -> PremiumAccessState {
        let product = try await loadProduct()
        let result = try await product.purchase()

        switch result {
        case let .success(verification):
            guard case let .verified(transaction) = verification else {
                throw PremiumEntitlementError.transactionUnverified
            }
            await transaction.finish()
            return await refreshState()
        case .pending:
            throw PremiumEntitlementError.purchasePending
        case .userCancelled:
            throw PremiumEntitlementError.purchaseCancelled
        @unknown default:
            throw PremiumEntitlementError.purchaseCancelled
        }
    }

    func restorePurchases() async throws -> PremiumAccessState {
        try await AppStore.sync()
        return await refreshState()
    }

    func presentOfferCodeRedemptionSheet() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else { return }
        Task { try? await AppStore.presentOfferCodeRedeemSheet(in: scene) }
    }

    /// Validates `code` against the build-configured invite code. Persists on success.
    @discardableResult
    func redeemInviteCode(_ code: String) -> Bool {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let expected = configuredInviteCode, normalized == expected else { return false }
        UserDefaults.standard.set(normalized, forKey: Self.redeemedInviteCodeKey)
        setState(.premium(nil))
        return true
    }

    // MARK: – Private

    @discardableResult
    private func refreshState() async -> PremiumAccessState {
        guard productID != nil else {
            // Keep invite-granted premium alive; only fall back to unavailable if no invite redeemed.
            if let saved = Self.savedRedeemedCode(), saved == configuredInviteCode {
                return setState(.premium(nil))
            }
            return setState(.unavailable(PremiumEntitlementError.missingProductID.localizedDescription))
        }

        do {
            let product = try await loadProduct()
            let hasEntitlement = try await hasActiveEntitlement(for: product.id)
            let state: PremiumAccessState = hasEntitlement
                ? .premium(makeProductInfo(from: product))
                : .freeTier(makeProductInfo(from: product))
            return setState(state)
        } catch {
            return setState(.error(error.localizedDescription))
        }
    }

    private func loadProduct() async throws -> Product {
        if let cachedProduct { return cachedProduct }
        guard let productID else { throw PremiumEntitlementError.missingProductID }
        let products = try await Product.products(for: [productID])
        guard let product = products.first else { throw PremiumEntitlementError.productNotFound }
        cachedProduct = product
        return product
    }

    private func hasActiveEntitlement(for productID: String) async throws -> Bool {
        for await entitlement in Transaction.currentEntitlements {
            guard case let .verified(transaction) = entitlement else { continue }
            guard transaction.productID == productID else { continue }
            if transaction.revocationDate == nil { return true }
        }
        return false
    }

    private func makeProductInfo(from product: Product) -> PremiumProductInfo {
        PremiumProductInfo(id: product.id, displayName: product.displayName, displayPrice: product.displayPrice)
    }

    @discardableResult
    private func setState(_ state: PremiumAccessState) -> PremiumAccessState {
        currentState = state
        observer?(state)
        return state
    }

    private static func savedRedeemedCode() -> String? {
        UserDefaults.standard.string(forKey: redeemedInviteCodeKey)
    }
}
