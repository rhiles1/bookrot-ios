import Foundation

/// Single home for build-time gating flags. Per spec, paywall gating hides
/// behind one `hardPaywall` constant + a single `entitlementActive` flag so a
/// freemium tier can be added later without rework.
public enum AppConfig {
    /// v1 ships a hard paywall after onboarding: the core loop requires an
    /// active subscription. Real StoreKit entitlement check arrives in M7.
    public static let hardPaywall = true

    /// True once the Family Controls entitlement + capability are live on the
    /// build. Live as of M2: paid Apple Developer account active, Family Controls
    /// capability added to all 4 targets. Gates the real Screen Time onboarding
    /// steps (authorization + app picker).
    public static let screenTimeAvailable = true

    // MARK: Links & contact
    //
    // Live legal pages are served by the Next.js site under `web/` (deployed to
    // Vercel); the support address is the public contact used here + in App
    // Store Connect.

    public static let privacyPolicyURL = URL(string: "https://bookrot-six.vercel.app/privacy")!
    public static let termsOfUseURL = URL(string: "https://bookrot-six.vercel.app/terms")!
    public static let supportEmail = "bookrot6@gmail.com"
}
