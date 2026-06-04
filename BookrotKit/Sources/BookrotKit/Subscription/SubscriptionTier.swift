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

    public var priceText: String {
        switch self {
        case .yearly: return "$99.99 / year"
        case .monthly: return "$19.99 / month"
        case .lifetime: return "$399.99 once"
        }
    }

    /// Short secondary line (e.g. effective monthly cost) for richer cards.
    public var subtitle: String? {
        switch self {
        case .yearly: return "Just $8.33/mo, billed yearly"
        case .monthly: return "Flexible, cancel anytime"
        case .lifetime: return "Pay once, yours forever"
        }
    }

    /// Promotional badge shown on the card, if any.
    public var badge: String? {
        switch self {
        case .yearly: return "3 DAYS FREE"
        case .monthly: return nil
        case .lifetime: return "BEST VALUE"
        }
    }
}
