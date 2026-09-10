import Foundation
import Observation
import RevenueCat
import StoreKit
import BookrotKit

/// RevenueCat owns StoreKit transactions. Only bookrot_pro grants app access.
@MainActor
@Observable
final class SubscriptionStore {
    static let entitlementID = "bookrot_pro"
    static let productIDs = SubscriptionTier.allCases.map(\.productID)

    private(set) var customerInfo: CustomerInfo?
    private(set) var offering: Offering?
    private(set) var entitlementsLoaded = false
    private(set) var isLoadingOffering = false
    private(set) var isWorking = false
    private(set) var lastErrorMessage: String?
    private(set) var offeringError: String?
    private(set) var configurationError: String?
    var notice: String?
    private var isRefreshingEntitlements = false

    var isEntitled: Bool {
        customerInfo?.entitlements[Self.entitlementID]?.isActive == true
    }

    /// Configure synchronously before SwiftUI can construct RevenueCatUI views.
    init() {
        guard !Purchases.isConfigured else { return }
        let key = (Bundle.main.object(forInfoDictionaryKey: "RevenueCatAPIKey") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            configurationError = "Purchases are not configured. Set REVENUECAT_API_KEY in the app's build settings."
            return
        }
        #if DEBUG
        Purchases.logLevel = .debug
        #else
        guard key.hasPrefix("appl_") else {
            configurationError = "Release builds require the RevenueCat Apple public SDK key."
            return
        }
        Purchases.logLevel = .warn
        #endif
        Purchases.configure(withAPIKey: key)
    }

    /// The root view owns this structured task, cancelling the stream on removal.
    func start() async {
        guard configurationError == nil else { return }
        async let info: Void = refreshEntitlements()
        async let catalog: Void = loadOffering()
        _ = await (info, catalog)
        for await info in Purchases.shared.customerInfoStream {
            guard !Task.isCancelled else { return }
            accept(info)
        }
    }

    func refreshEntitlements() async {
        guard configurationError == nil, !isRefreshingEntitlements else { return }
        isRefreshingEntitlements = true
        defer { isRefreshingEntitlements = false }
        do {
            var info = try await Purchases.shared.customerInfo()
            // Import existing StoreKit subscribers before showing the new
            // RevenueCat gate. Sync once per anonymous customer, never restore
            // automatically or trust local state as a RevenueCat entitlement.
            let migrationKey = "revenueCatMigration.v1.\(Purchases.shared.appUserID)"
            let usesAppleStore = (Bundle.main.object(forInfoDictionaryKey: "RevenueCatAPIKey") as? String)?.hasPrefix("appl_") == true
            if usesAppleStore,
               info.entitlements[Self.entitlementID]?.isActive != true,
               !UserDefaults.standard.bool(forKey: migrationKey) {
                for await result in StoreKit.Transaction.currentEntitlements {
                    guard case .verified(let transaction) = result,
                          transaction.revocationDate == nil,
                          transaction.expirationDate.map({ $0 > Date() }) ?? true else { continue }
                    info = try await Purchases.shared.syncPurchases()
                    // Retry after failure; never mark an unsuccessful sync done.
                    UserDefaults.standard.set(true, forKey: migrationKey)
                    break
                }
            }
            accept(info)
        } catch {
            // Keep the last known access on a transient failure. An initial
            // failure stays unknown, with retry UI instead of an incorrect gate.
            lastErrorMessage = error.localizedDescription
        }
    }

    func accept(_ info: CustomerInfo) {
        customerInfo = info
        entitlementsLoaded = true
        lastErrorMessage = nil
    }

    func loadOffering() async {
        guard configurationError == nil, !isLoadingOffering else { return }
        isLoadingOffering = true
        offeringError = nil
        defer { isLoadingOffering = false }
        do {
            let current = try await Purchases.shared.offerings().current
            guard let current, !current.availablePackages.isEmpty else {
                offeringError = "No plans are available right now. Please try again later."
                return
            }
            offering = current
        } catch {
            offeringError = error.localizedDescription
        }
    }

    /// For custom SwiftUI purchase buttons; RevenueCatUI handles its own purchases.
    @discardableResult
    func purchase(tier: SubscriptionTier) async -> Bool {
        guard configurationError == nil, !isWorking else { return false }
        // Packages keep Test Store and Apple product identifiers independent.
        let package = switch tier {
        case .yearly: offering?.annual
        case .monthly: offering?.monthly
        }
        guard let package else {
            notice = "That option isn't available right now. Please try again later."
            return false
        }
        isWorking = true
        notice = nil
        defer { isWorking = false }
        do {
            let result = try await Purchases.shared.purchase(package: package)
            accept(result.customerInfo)
            guard !result.userCancelled else { return false }
            if !isEntitled {
                notice = "The purchase completed, but bookrot Pro is not active yet. Try Restore Purchases or contact support."
            }
            return isEntitled
        } catch {
            report(error)
            return false
        }
    }

    func restore() async {
        guard configurationError == nil, !isWorking else { return }
        isWorking = true
        notice = nil
        defer { isWorking = false }
        do {
            restored(try await Purchases.shared.restorePurchases())
        } catch {
            report(error)
        }
    }

    func restored(_ info: CustomerInfo) {
        accept(info)
        notice = isEntitled ? "Your bookrot Pro access has been restored."
            : "No active bookrot Pro purchase was found for this account."
    }

    func report(_ error: Error) {
        let purchaseError = error as NSError
        guard purchaseError.domain == ErrorCode.errorDomain else {
            notice = error.localizedDescription
            return
        }
        switch purchaseError.code {
        case ErrorCode.purchaseCancelledError.rawValue:
            break
        case ErrorCode.paymentPendingError.rawValue:
            notice = "Your purchase is awaiting approval. Access will update when the purchase completes."
        default:
            notice = error.localizedDescription
        }
    }
}
