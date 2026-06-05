import Foundation
import StoreKit
import BookrotKit

/// StoreKit 2 wrapper: loads the three products, runs purchases/restore, tracks
/// the live entitlement, and listens for transaction updates. The whole app's
/// access gate reads `isEntitled` from here.
@MainActor
@Observable
final class SubscriptionStore {

    /// Loaded products, sorted in tier display order (yearly, monthly, lifetime).
    private(set) var products: [Product] = []

    /// Product IDs the user is currently entitled to (active subs + lifetime).
    private(set) var purchasedProductIDs: Set<String> = []

    /// Intro-offer eligibility per product (the free trial only shows when true).
    private(set) var introEligibility: [String: Bool] = [:]

    /// True once we've evaluated entitlements at least once, so the root gate
    /// doesn't flash a paywall at entitled users while StoreKit warms up.
    private(set) var entitlementsLoaded = false

    private(set) var isWorking = false
    private(set) var lastErrorMessage: String?

    private var updatesTask: Task<Void, Never>?

    static let productIDs = SubscriptionTier.allCases.map(\.productID)

    /// Access is granted when the user holds any active subscription or the
    /// lifetime unlock.
    var isEntitled: Bool { !purchasedProductIDs.isEmpty }

    /// Begin listening for transactions and load products + entitlements. Safe to
    /// call once on launch.
    func start() async {
        if updatesTask == nil {
            updatesTask = listenForTransactions()
        }
        await loadProducts()
        await refreshEntitlements()
        await refreshIntroEligibility()
    }

    func loadProducts() async {
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = loaded.sorted { Self.order($0.id) < Self.order($1.id) }
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func product(for tier: SubscriptionTier) -> Product? {
        products.first { $0.id == tier.productID }
    }

    /// Live, localized price for a tier, falling back to the static string until
    /// products load.
    func priceText(for tier: SubscriptionTier) -> String {
        guard let product = product(for: tier) else { return tier.priceText }
        switch tier {
        case .monthly: return "\(product.displayPrice) / month"
        case .yearly: return "\(product.displayPrice) / year"
        case .lifetime: return "\(product.displayPrice) once"
        }
    }

    // MARK: Purchase / restore

    @discardableResult
    func purchase(tier: SubscriptionTier) async -> Bool {
        guard let product = product(for: tier) else {
            lastErrorMessage = "That option isn't available right now."
            return false
        }
        return await purchase(product)
    }

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        isWorking = true
        defer { isWorking = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try Self.checkVerified(verification)
                await transaction.finish()
                await refreshEntitlements()
                await refreshIntroEligibility()
                return isEntitled
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    func restore() async {
        isWorking = true
        defer { isWorking = false }
        try? await AppStore.sync()
        await refreshEntitlements()
        await refreshIntroEligibility()
    }

    // MARK: Entitlements

    func refreshEntitlements() async {
        var ids = Set<String>()
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? Self.checkVerified(result) else { continue }
            if transaction.revocationDate == nil {
                ids.insert(transaction.productID)
            }
        }
        purchasedProductIDs = ids
        entitlementsLoaded = true
    }

    func refreshIntroEligibility() async {
        var next: [String: Bool] = [:]
        for product in products {
            guard let info = product.subscription else { continue }
            next[product.id] = await info.isEligibleForIntroOffer
        }
        introEligibility = next
    }

    /// True when the user should still see the free-trial offer for a tier.
    func showsFreeTrial(for tier: SubscriptionTier) -> Bool {
        guard tier.hasFreeTrial else { return false }
        // Default to the configured offer until eligibility resolves.
        return introEligibility[tier.productID] ?? true
    }

    // MARK: Helpers

    private func listenForTransactions() -> Task<Void, Never> {
        Task(priority: .background) { [weak self] in
            for await update in Transaction.updates {
                guard let self else { continue }
                if let transaction = try? Self.checkVerified(update) {
                    await transaction.finish()
                    await self.refreshEntitlements()
                    await self.refreshIntroEligibility()
                }
            }
        }
    }

    private nonisolated static func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error): throw error
        case .verified(let safe): return safe
        }
    }

    private static func order(_ productID: String) -> Int {
        SubscriptionTier.allCases.firstIndex { $0.productID == productID } ?? .max
    }
}
