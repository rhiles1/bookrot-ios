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
    }

    private var entitlementSplash: some View {
        VStack(spacing: 16) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 44))
                .foregroundStyle(OnboardingTheme.accent)
            ProgressView()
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
        // Debug hooks for simulator testing: `-skipPaywall 1` bypasses the gate,
        // and when no products load (no StoreKit config / no network) we don't
        // lock the app out of testing.
        if UserDefaults.standard.bool(forKey: "skipPaywall") { return false }
        if store.products.isEmpty { return false }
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
