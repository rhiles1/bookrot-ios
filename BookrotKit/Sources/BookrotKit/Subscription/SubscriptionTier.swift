import Foundation

/// The subscription levels shown on the paywall. v1 mock for the onboarding
/// paywall; real StoreKit products are wired in M7. Identifiers match the
/// planned product IDs so M7 can map directly.
public enum SubscriptionTier: String, CaseIterable, Codable, Identifiable, Sendable {
    case yearly
    case monthly
    case lifetime

    public var id: String { rawValue }

    public var productID: String {
        switch self {
        case .yearly: return "com.bookrot.yearly"
        case .monthly: return "com.bookrot.monthly"
        case .lifetime: return "com.bookrot.lifetime"
        }
    }

    public var title: String {
        switch self {
        case .yearly: return "Yearly"
        case .monthly: return "Monthly"
        case .lifetime: return "Lifetime"
        }
    }

    /// Fallback price text used only until live StoreKit prices load. The real
    /// localized price comes from the `Product` at runtime.
    public var priceText: String {
        switch self {
        case .yearly: return "$49.99 / year"
        case .monthly: return "$7.99 / month"
        case .lifetime: return "$99.99 once"
        }
    }

    /// Short secondary line (e.g. effective monthly cost) for richer cards.
    public var subtitle: String? {
        switch self {
        case .yearly: return "7-day free trial, then $49.99/yr"
        case .monthly: return "Flexible, cancel anytime"
        case .lifetime: return "Pay once, yours forever"
        }
    }

    /// Promotional badge shown on the card, if any.
    public var badge: String? {
        switch self {
        case .yearly: return "7 DAYS FREE"
        case .monthly: return nil
        case .lifetime: return "BEST VALUE"
        }
    }

    /// Whether this tier offers an introductory free trial.
    public var hasFreeTrial: Bool { self == .yearly }
}
