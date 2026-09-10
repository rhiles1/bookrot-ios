# RevenueCat setup for bookrot

## Current configuration — verified September 10, 2026

Only two plans are offered: **$2.99/month** and **$29.99/year with a 7-day introductory free trial for eligible customers**. These USD prices and the annual trial agree with `bookrot/Products.storekit`. That file is a local test fixture, not proof of App Store Connect production configuration.

The RevenueCat Test Store originally had the same prices but no annual trial, plus a lifetime package. With the user's approval, the default offering was corrected:

| Package | Current Test Store product | Price | Trial |
| --- | --- | --- | --- |
| `$rc_annual` | `talos.bookrot.bookrot_yearly_trial7` | USD 29.99/year | 1 week; eligible when no prior purchase |
| `$rc_monthly` | `talos.bookrot.bookrot_monthly` | USD 2.99/month | None |

RevenueCat does not allow editing an existing Test Store product's subscription settings. The replacement annual test product was created and attached to `bookrot_pro`, then mapped into `$rc_annual`. The old annual and lifetime products and entitlement attachments were preserved; neither is currently offered. No purchases were made. The original three-option paywall draft remains inactive and unattached.

**Published paywall:** [bookrot Pro — Monthly & Annual](https://app.revenuecat.com/projects/1a9df63f/paywalls/wf8fbedf58c3a645bb/builder), based on the **two-option Feature List** template, attached to the `default` offering. The introductory preview shows **7 days free, then $29.99/year** on Annual and **$2.99/month** on Monthly. The annual trial claim is shown only with an eligible introductory offer; the normal annual price appears otherwise. The purchase button consistently says Subscribe. Prices are dynamic, and the disclosure uses the selected package's price and renewal period.

**Trial badge:** a blue rounded **7 DAYS FREE** badge appears beside Annual only for the introductory-offer eligibility rule. It is hidden by default. Published and verified in the running Debug simulator, with the annual renewal price still clearly displayed.

**Annual savings badge:** published a secondary outlined blue `SAVE {{ product.relative_discount }}` pill beside Annual, visible both with and without introductory-offer eligibility. The trial badge remains solid blue and eligibility-only. RevenueCat calculates the localized discount dynamically from package prices; the editor's sample is 19%, while the running US Test Store simulator renders **SAVE 17%** alongside **7 DAYS FREE**. The exact annual-total comparison is $35.88 (12 × $2.99) versus $29.99, saving $5.89 or approximately 16.4%; the SDK's displayed percentage differs from that exact calculation. No hardcoded global percentage is used. The editor does not support an empty-discount visibility condition here, so revisit badge visibility if annual ceases to be cheaper than monthly in any storefront. No app rebuild is required.

**Theme update:** the published paywall now matches the native iOS blue accent, with blue feature icons, Subscribe button, and selected annual card. Light mode uses a white background and pale-blue selection; dark mode uses black and dark navy. Both previews were visually checked, and the introductory rule still shows “7 days free, then $29.99/year.” The published version was verified in RevenueCat. No app rebuild is required for this remote paywall change.

The paywall includes Restore, automatic-renewal disclosure, and verified URLs:

- Terms: https://bookrot-six.vercel.app/terms
- Privacy: https://bookrot-six.vercel.app/privacy

**Customer Center:** purchase history enabled; existing restore, plan-change, management, and refund flows retained. Support email set to `bookrot6@gmail.com` and contact support shown to all customers. Additional support metadata routing remains off.

## 1. Swift Package installation

Already installed in `bookrot.xcodeproj`: `https://github.com/RevenueCat/purchases-ios-spm.git`, Up to Next Major Version from **5.89.0**, with **RevenueCat** and **RevenueCatUI** linked only to the main app. The resolved package version is included in the app workspace. Screen Time extensions and BookrotKit do not depend on RevenueCat.

To reproduce in another project: Xcode → File → Add Package Dependencies → paste the URL → choose the version rule → add RevenueCat and RevenueCatUI to the app target. Enable In-App Purchase capability. Do not add a duplicate dependency to this project. [Installation documentation](https://www.revenuecat.com/docs/getting-started/installation/ios).

## 2. SDK configuration and production keys

In the app target's Build Settings, search for `REVENUECAT_API_KEY`:

| Configuration | Value |
| --- | --- |
| Debug | `test_hYJBCEwNZTmWurWaGRBwXxcibyn` (configured) |
| Release | `appl_wdSMehXlddNaZqZVPUtBkXlfMUd` (configured for bookrot App Store) |

`Config/bookrot-Info.plist` expands that setting into `RevenueCatAPIKey` and is merged with Xcode's generated app metadata. `SubscriptionStore.init()` configures Purchases synchronously before RevenueCatUI renders. Debug logs are enabled only in Debug. Release refuses a missing or non-Apple key with an unavailable state. Public SDK keys are designed for client apps; never embed a secret RevenueCat REST API key.

The Test Store key uses RevenueCat's simulated checkout. Apple sandbox and TestFlight use the Apple public SDK key, with Apple choosing the sandbox environment. Never distribute a Test Store build. The shared Xcode scheme has its local StoreKit configuration disabled. [Test Store documentation](https://www.revenuecat.com/docs/test-and-launch/sandbox/test-store).

## 3. Apple product setup before distribution

The existing approved App Store subscriptions were verified directly in App Store Connect and added to RevenueCat. Their identifiers differ from the original requested `talos.bookrot.bookrot_*` identifiers. Reuse the approved products; do not create duplicate subscriptions.

| Apple product identifier | Verified current US configuration | RevenueCat package |
| --- | --- | --- |
| `com.bookrot.monthly` | Approved, USD 2.99/month, no introductory offer | `$rc_monthly` |
| `com.bookrot.yearly` | Approved, USD 29.99/year, **7-day free introductory trial for eligible customers** | `$rc_annual` |

Both are available in all 175 listed countries/regions and belong to the existing `bookrot premium` subscription group (`22136932`). Apple currently ranks monthly at level 1 and yearly at level 3; review aligning them to one service level because both unlock the same Pro features. App localizations and review screenshots already exist.

**Annual trial configured and verified:** on September 10, 2026, the user authorized a worldwide 7-day trial. App Store Connect now lists a Current Introductory Offer for `com.bookrot.yearly`: **Free for the first week**, **175 countries or regions**, **Sep 10, 2026 to No End Date**. All 175 country rows were checked in the confirmation screen before saving. This resolves the earlier mismatch with the app fixture and RevenueCat Test Store. The monthly subscription has no trial. Apple determines customer eligibility, and the paywall displays introductory terms only when eligible. This verifies dashboard configuration; Apple sandbox checkout still needs end-to-end testing.

**Connected:** RevenueCat Apple app `app84f2063640`, bundle `talos.bookrot`, App Store ID `6777186163`. The In-App Purchase key named `bookrot RevenueCat` (ID `P47NA29394`) was generated, uploaded, and validated successfully by RevenueCat. Its private `.p8` file remains in Downloads, outside the repository; keep a secure backup because Apple permits downloading it only once. Never commit or embed this private key. Both Apple's production and sandbox notification URLs were saved to this RevenueCat app's notification endpoint.

Both Apple products are attached to `bookrot_pro` and mapped to the corresponding packages in `default`, alongside the existing Test Store products. Only monthly and yearly are offered. `SubscriptionTier` and the local StoreKit fixture now use the verified Apple IDs. Custom purchase code selects package types, allowing Test Store and Apple to use different identifiers.

The separate App Store Connect API key for automatic product imports/status/price synchronization is not configured; Apple shows Request Access for that API. Products were added manually using the verified identifiers. The required In-App Purchase key is configured and valid. RevenueCat's catalog status check may therefore say “Could not check”; Apple itself shows Approved.

**RevenueCat account email is confirmed.** The email verification succeeded and the unconfirmed banner disappeared after reload.

**App Store submission:** version **1.3 (17)** was submitted successfully on September 10, 2026 and is **Waiting for Review**. Submission ID: `865253d4-acf3-4241-bd39-0b6a3ab5c703`. Automatic release after approval is enabled. The archive and upload succeeded, the archived app's production Apple SDK key was verified, and all 48 BookrotKit tests passed. The new listing corrects the old prices and removes lifetime from the offered plans. Apple approval is pending; this update is not live yet.

**Privacy:** App Store Connect's published privacy label now declares Purchase History for App Functionality and Analytics, not linked to identity and not used for tracking, consistent with the anonymous RevenueCat configuration. Website privacy and subscription terms have been updated to describe RevenueCat purchase processing and trial eligibility.

The website update was deployed successfully through Vercel to https://bookrot-six.vercel.app and verified on the live privacy page. Vercel CLI authentication is complete.

**Legacy purchaser protection:** Apple has an approved non-consumable `com.bookrot.lifetime` (App Store ID `6777190466`). It is now registered in RevenueCat as `prod4fe8bd5b12` and attached to `bookrot_pro`, with **no offering association**. This preserves prior buyers' access and does not add a third plan for sale.

The owner clarified that they are the only prior subscriber. The submitted build preserves that access; there is no broader subscriber migration to coordinate. Resetting an Apple sandbox tester's purchase history can restore test trial eligibility, but deleting RevenueCat customer data does not reset a regular Apple Account's introductory-offer history.

[Entitlement setup](https://www.revenuecat.com/docs/getting-started/entitlements), [offerings](https://www.revenuecat.com/docs/offerings/overview), and [Apple testing](https://www.revenuecat.com/docs/test-and-launch/sandbox/apple-app-store).

## 4. SwiftUI lifecycle, customer info, and access

`RootView` owns an observable, main-actor `SubscriptionStore`, injects it using `.environment(store)`, and starts its structured task. Customer info and offerings load independently. The task observes `customerInfoStream` and cancels when the root disappears. Foreground transitions refresh customer info according to the SDK cache policy.

Only this check grants access:

```swift
customerInfo?.entitlements["bookrot_pro"]?.isActive == true
```

Never grant access based on `willRenew`, purchase history, product loading, or a locally persisted Boolean. Cancellation can leave access active until expiration. The SDK stream reports SDK updates, not real-time server push notifications. The initial customer-info failure shows retry UI; later transient failures retain the last known info. [Customer info documentation](https://www.revenuecat.com/docs/customers/customer-info).

The app currently has no account authentication and uses RevenueCat's managed anonymous identity. If app accounts are added, log in with a stable non-email account ID, apply returned customer info, and explicitly handle sign-out and restore-transfer policy. Do not generate new IDs each launch.

Before migrating a paid installed base, import all historically sold product IDs into RevenueCat and retain their entitlement mappings, even when no longer offered. The approved `com.bookrot.monthly` and `com.bookrot.yearly` products are mapped to Pro. Build 17 checks verified current StoreKit entitlements when RevenueCat reports no active Pro entitlement, and performs a one-time `syncPurchases()` for an existing purchaser before resolving the access gate. Successful syncs are recorded per RevenueCat customer; failed syncs can retry. Test Store bypasses this Apple migration. Existing users can also restore explicitly. End-to-end migration with an existing Apple sandbox subscriber remains untested. [Migration documentation](https://www.revenuecat.com/docs/migrating-to-revenuecat/migrating-existing-subscriptions).

## 5. Paywall, purchases, and Customer Center

The shared `PaywallView` embeds `RevenueCatUI.PaywallView(offering:displayCloseButton:)` during onboarding and at the hard access gate. RevenueCatUI handles checkout, eligibility, localization, and StoreKit transaction finishing. Completion callbacks apply the returned customer info. A purchase without active `bookrot_pro` displays a useful notice rather than granting access.

Custom SwiftUI purchase buttons can call `await store.purchase(tier: .yearly)` or `.monthly`; the store selects `offering.annual` or `offering.monthly` and calls `Purchases.shared.purchase(package:)`. It guards duplicate taps, ignores cancellation, reports pending approval without granting access, and presents other errors. Restore errors and restore-with-no-entitlement have distinct feedback.

Settings presents `CustomerCenterView`, applies restored customer info, and refreshes on dismissal. Apple's Manage Subscription sheet remains available. [Paywall presentation](https://www.revenuecat.com/docs/tools/paywalls/displaying-paywalls), [Customer Center](https://www.revenuecat.com/docs/tools/customer-center/customer-center-integration-ios).

## 6. Validation and manual tests

A fresh simulator named `bookrot Trial Preview` was created and the current Debug build launched with the Test Store key on September 10, 2026. Visual verification confirmed the published blue paywall displays **7 days free, then $29.99/year** for Annual and **$2.99/month** for Monthly. No purchase was made. This confirms Test Store presentation, not Apple account eligibility. App Store Connect currently lists no sandbox test accounts, so no Apple sandbox purchase history was reset.

The production-key update passed a Release simulator build, and the built app plist was checked to contain the Apple public SDK key. `git diff --check` passed. Both Apple product entitlement attachments and offering mappings were verified in the dashboard. No Apple sandbox or real purchase has been completed yet.

The initial integration passed Debug and Release simulator builds and all 48 existing BookrotKit tests. A simulator launch confirmed Test Store connectivity. The two-plan correction is also checked with a Debug simulator build. Dashboard verification confirmed the one-week trial, $29.99 yearly price, $2.99 monthly price, entitlement attachment, saved package mapping, published paywall, trial-preview wording, legal URLs, and saved Customer Center settings. No checkout was completed.

After launching the latest Debug build, test:

1. New eligible user: annual says 7 days free, then the correct annual price; monthly has no trial.
2. Select each package and verify price/renewal terms and successful unlock.
3. Cancellation, failure, and pending approval do not grant access.
4. Trial-ineligible customer sees normal annual terms without a trial promise.
5. Restore with purchases, restore with none, network failure, reinstall, and another device.
6. Expiration, refund/revocation, and cancellation while still active.
7. Offline startup and cached-subscriber behavior.
8. Customer Center and Apple's subscription management in Apple sandbox before release.

## Complete application code examples

These are snapshots of the actual source files. Edit the source files when changing implementation.

### BookrotKit/Sources/BookrotKit/Subscription/SubscriptionTier.swift

```swift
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
```

### bookrot/Subscription/SubscriptionStore.swift

```swift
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
```

### bookrot/Subscription/PaywallView.swift

```swift
import SwiftUI
import RevenueCatUI
import BookrotKit

/// Shared by onboarding and the root access gate. RevenueCat renders localized
/// prices and eligible offers from the current offering's published paywall.
struct PaywallView: View {
    @Environment(SubscriptionStore.self) private var store

    var body: some View {
        Group {
            if let error = store.configurationError {
                ContentUnavailableView("Purchases unavailable", systemImage: "exclamationmark.triangle",
                                       description: Text(error))
            } else if let offering = store.offering {
                RevenueCatUI.PaywallView(offering: offering, displayCloseButton: false)
                    .onPurchaseCompleted { info in
                        store.accept(info)
                        if !store.isEntitled {
                            store.notice = "Your purchase completed, but bookrot Pro is not active yet. Please restore purchases or contact support."
                        }
                    }
                    .onRestoreCompleted { info in store.restored(info) }
                    .onPurchaseFailure { error in store.report(error) }
                    .onRestoreFailure { error in store.report(error) }
            } else if store.isLoadingOffering {
                ProgressView("Loading plans…")
            } else {
                ContentUnavailableView {
                    Label("Plans unavailable", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(store.offeringError ?? "Please load the available plans to continue.")
                } actions: {
                    Button("Try again") { Task { await store.loadOffering() } }
                    Button("Restore Purchases") { Task { await store.restore() } }
                        .disabled(store.isWorking)
                    Link("Contact support", destination: URL(string: "mailto:\(AppConfig.supportEmail)")!)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { if store.offering == nil { await store.loadOffering() } }
    }
}
```

### bookrot/RootView.swift

```swift
import SwiftUI
import BookrotKit

/// Top-level routing: first-run users see onboarding; afterward access is gated
/// by an active subscription (hard paywall), then they land in the main app.
struct RootView: View {
    // Debug launch args: `-onboardingStartStep N` jumps into onboarding at step N;
    // `-replayOnboarding 1` forces onboarding from the start; `-skipOnboarding 1`
    // forces the main app.
    @State private var onboardingComplete =
        (OnboardingStore.isComplete || UserDefaults.standard.bool(forKey: "skipOnboarding"))
        && UserDefaults.standard.integer(forKey: "onboardingStartStep") == 0
        && !UserDefaults.standard.bool(forKey: "replayOnboarding")

    @State private var store = SubscriptionStore()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("settings.appearance") private var appearance: AppAppearance = .system

    var body: some View {
        Group {
            if !onboardingComplete {
                OnboardingContainerView {
                    withAnimation { onboardingComplete = true }
                }
            } else if checkingEntitlement {
                entitlementSplash
            } else if gated {
                PaywallView()
            } else {
                MainTabView(replayOnboarding: {
                    OnboardingStore.reset()
                    withAnimation { onboardingComplete = false }
                })
            }
        }
        .environment(store)
        .preferredColorScheme(appearance.colorScheme)
        .task { await store.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.refreshEntitlements() } }
        }
        .alert("Purchases", isPresented: Binding(
            get: { store.notice != nil },
            set: { if !$0 { store.notice = nil } }
        )) {
            Button("OK") { store.notice = nil }
        } message: {
            Text(store.notice ?? "")
        }
    }

    private var entitlementSplash: some View {
        VStack(spacing: 16) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 44))
                .foregroundStyle(OnboardingTheme.accent)
            if let error = store.configurationError ?? store.lastErrorMessage {
                Text("Unable to check bookrot Pro access").font(.headline)
                Text(error).font(.footnote).multilineTextAlignment(.center)
                if store.configurationError == nil {
                    Button("Try again") { Task { await store.refreshEntitlements() } }
                }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Show a brief splash while the first entitlement check runs (hard paywall
    /// only), so entitled users never flash the paywall.
    private var checkingEntitlement: Bool {
        AppConfig.hardPaywall && !store.entitlementsLoaded
    }

    /// Whether to block access behind the paywall. We wait for the first
    /// entitlement check so entitled users never see a flash of the paywall.
    private var gated: Bool {
        guard AppConfig.hardPaywall, store.entitlementsLoaded, !store.isEntitled else { return false }
        #if DEBUG
        // Explicit developer bypass; a failed product load never grants access.
        if UserDefaults.standard.bool(forKey: "skipPaywall") { return false }
        #endif
        return true
    }
}

struct MainTabView: View {
    let replayOnboarding: () -> Void
    @State private var selection = 0

    var body: some View {
        TabView(selection: $selection) {
            LibraryView()
                .tabItem { Label("Library", systemImage: "book.fill") }
                .tag(1)
            HomeView(openRead: { selection = 1 }, openSettings: { selection = 2 })
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(0)
            SettingsView(replayOnboarding: replayOnboarding)
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(2)
        }
    }
}

#Preview {
    RootView()
}
```
