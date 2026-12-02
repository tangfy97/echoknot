import Foundation
import StoreKit

@MainActor
protocol PremiumEntitlementServing: AnyObject {
    var currentState: PremiumAccessState { get }
    /// Whether this Apple Account can still start the free trial.
    var isEligibleForTrial: Bool { get }
    func startObserving(_ onChange: @escaping @MainActor (PremiumAccessState) -> Void)
    func restorePurchases() async throws -> PremiumAccessState
    /// Re-reads the subscription, e.g. right after a purchase.
    func refresh() async
    /// What the AI server needs to apply Premium limits. Nil without an active subscription.
    func currentProof() async -> PremiumProof?
}

/// Reads the Premium subscription group from StoreKit 2. A subscription counts while it is
/// active or in its billing grace period; Apple verifies the transactions on the device.
@MainActor
final class PremiumEntitlementService: PremiumEntitlementServing {
    static let shared = PremiumEntitlementService()

    private var observer: (@MainActor (PremiumAccessState) -> Void)?
    private var updatesTask: Task<Void, Never>?
    private(set) var currentState: PremiumAccessState = .checking
    private(set) var isEligibleForTrial = true

    func startObserving(_ onChange: @escaping @MainActor (PremiumAccessState) -> Void) {
        observer = onChange
        observer?(currentState)

        updatesTask?.cancel()
        updatesTask = Task { [weak self] in
            await self?.refresh()
            for await update in Transaction.updates {
                if case let .verified(transaction) = update {
                    await transaction.finish()
                }
                await self?.refresh()
            }
        }
    }

    func restorePurchases() async throws -> PremiumAccessState {
        try await AppStore.sync()
        await refresh()
        return currentState
    }

    func refresh() async {
        isEligibleForTrial = await Product.SubscriptionInfo.isEligibleForIntroOffer(for: PremiumProducts.groupID)
        do {
            let active = try await Self.activeStatus()
            setState(active == nil ? .freeTier : .premium)
        } catch {
            setState(.error(error.localizedDescription))
        }
    }

    func currentProof() async -> PremiumProof? {
        guard let status = try? await Self.activeStatus() else { return nil }
        return PremiumProof(
            transaction: status.transaction.jwsRepresentation,
            renewal: status.state == .inGracePeriod ? status.renewalInfo.jwsRepresentation : nil
        )
    }

    // MARK: – Private

    /// The group's subscription that grants Premium now, if any.
    private static func activeStatus() async throws -> Product.SubscriptionInfo.Status? {
        let statuses = try await Product.SubscriptionInfo.status(for: PremiumProducts.groupID)
        return statuses.first { status in
            guard status.state == .subscribed || status.state == .inGracePeriod,
                  case let .verified(transaction) = status.transaction else { return false }
            return PremiumProducts.all.contains(transaction.productID) && transaction.revocationDate == nil
        }
    }

    private func setState(_ state: PremiumAccessState) {
        currentState = state
        observer?(state)
    }
}
