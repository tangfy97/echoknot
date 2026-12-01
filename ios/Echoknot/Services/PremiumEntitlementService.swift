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
    /// The signed transaction behind an active Premium subscription, sent to the AI server
    /// so it can apply Premium limits. Nil when there is none.
    func currentEntitlementJWS() async -> String?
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

    private let productID: String?
    private var cachedProduct: Product?
    private var observer: (@MainActor (PremiumAccessState) -> Void)?
    private var updatesTask: Task<Void, Never>?
    private(set) var currentState: PremiumAccessState = .checking

    /// App Store builds must not grant paid access from a bundled shared secret.
    var hasInviteCodePath: Bool { false }

    init(
        productID: String? = Bundle.main.object(forInfoDictionaryKey: "PREMIUM_SUBSCRIPTION_PRODUCT_ID") as? String
    ) {
        let trimmedProduct = productID?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.productID = trimmedProduct?.isEmpty == false ? trimmedProduct : nil

        if self.productID == nil {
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

    /// Production premium access is granted only through StoreKit purchases or App Store offer codes.
    @discardableResult
    func redeemInviteCode(_ code: String) -> Bool {
        false
    }

    func currentEntitlementJWS() async -> String? {
        guard let productID else { return nil }
        for await entitlement in Transaction.currentEntitlements {
            guard case let .verified(transaction) = entitlement,
                  transaction.productID == productID,
                  transaction.revocationDate == nil else { continue }
            return entitlement.jwsRepresentation
        }
        return nil
    }

    // MARK: – Private

    @discardableResult
    private func refreshState() async -> PremiumAccessState {
        guard productID != nil else {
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

}
