import SwiftUI

/// Top-level routing: first-run users see onboarding; afterward they land in the
/// app (currently the M0 debug screen, replaced by the dashboard/reader later).
struct RootView: View {
    // Debug launch args: `-onboardingStartStep N` jumps into onboarding at step N;
    // `-replayOnboarding 1` forces onboarding from the start; `-skipOnboarding 1`
    // forces the main app.
    @State private var onboardingComplete =
        (OnboardingStore.isComplete || UserDefaults.standard.bool(forKey: "skipOnboarding"))
        && UserDefaults.standard.integer(forKey: "onboardingStartStep") == 0
        && !UserDefaults.standard.bool(forKey: "replayOnboarding")

    @AppStorage("settings.appearance") private var appearance: AppAppearance = .system

    var body: some View {
        Group {
            if onboardingComplete {
                MainTabView(replayOnboarding: {
                    OnboardingStore.reset()
                    withAnimation { onboardingComplete = false }
                })
            } else {
                OnboardingContainerView {
                    withAnimation { onboardingComplete = true }
                }
            }
        }
        .preferredColorScheme(appearance.colorScheme)
    }
}

struct MainTabView: View {
    let replayOnboarding: () -> Void
    @State private var selection = 0
    @AppStorage("settings.showDebugTab") private var showDebugTab = false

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
            if showDebugTab {
                NavigationStack { ContentView() }
                    .tabItem { Label("Debug", systemImage: "ladybug.fill") }
                    .tag(3)
            }
        }
    }
}

#Preview {
    RootView()
}
