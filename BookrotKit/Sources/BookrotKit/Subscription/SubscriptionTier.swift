import Foundation

/// The subscription levels shown on the paywall. Identifiers match the App
/// Store Connect product IDs. v1 sells two auto-renewables: yearly (with a
/// 7-day free trial) and monthly.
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

    /// Fallback price text used only until live StoreKit prices load. The real
    /// localized price comes from the `Product` at runtime.
    public var priceText: String {
        switch self {
        case .yearly: return "$29.99 / year"
        case .monthly: return "$2.99 / month"
        }
    }

    /// Short secondary line (e.g. trial terms) for richer cards.
    public var subtitle: String? {
        switch self {
        case .yearly: return "7-day free trial, then $29.99/yr"
        case .monthly: return "Flexible, cancel anytime"
        }
    }

    /// Promotional badge shown on the card, if any.
    public var badge: String? {
        switch self {
        case .yearly: return "7 DAYS FREE"
        case .monthly: return nil
        }
    }

    /// Whether this tier offers an introductory free trial.
    public var hasFreeTrial: Bool { self == .yearly }
}
