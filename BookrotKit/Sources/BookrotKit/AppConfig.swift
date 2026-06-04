import Foundation

/// Single home for build-time gating flags. Per spec, paywall gating hides
/// behind one `hardPaywall` constant + a single `entitlementActive` flag so a
/// freemium tier can be added later without rework.
public enum AppConfig {
    /// v1 ships a hard paywall after onboarding: the core loop requires an
    /// active subscription. Real StoreKit entitlement check arrives in M7.
    public static let hardPaywall = true

    /// True once the Family Controls entitlement + capability are live on the
    /// build. Flip on after the paid Apple Developer account is active and the
    /// capability is added in Xcode. Gates the real Screen Time onboarding steps.
    public static let screenTimeAvailable = false
}
