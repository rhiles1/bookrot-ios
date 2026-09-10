import Foundation

/// Store identifiers shared by the app and subscription setup documentation.
/// Prices, trial eligibility, and promotional copy come from RevenueCatUI.
public enum SubscriptionTier: String, CaseIterable, Codable, Identifiable, Sendable {
    case yearly
    case monthly

    public var id: String { rawValue }

    public var productID: String {
        switch self {
        case .yearly: return "com.bookrot.yearly"
        case .monthly: return "com.bookrot.monthly"
        }
    }

    public var title: String {
        switch self {
        case .yearly: return "Yearly"
        case .monthly: return "Monthly"
        }
    }
}
