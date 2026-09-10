import SwiftUI
import UIKit
import StoreKit
import RevenueCatUI
import BookrotKit
import FamilyControls

struct SettingsView: View {
    @State private var vm = SettingsViewModel()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(SubscriptionStore.self) private var store
    @State private var showManageSubscriptions = false
    @State private var showCustomerCenter = false
    @AppStorage("settings.bionicReading") private var bionicReading = false
    @AppStorage("settings.appearance") private var appearance: AppAppearance = .system

    /// Hidden developer tools, revealed by the 5-tap easter egg below. Default
    /// off so a shipping build shows none of the admin/test controls.
    @AppStorage("settings.devToolsUnlocked") private var devToolsUnlocked = false
    /// Counts taps on the "Reset balance at midnight" label toward the egg.
    @State private var secretTaps = 0

    /// Resets onboarding and routes back to it (provided by RootView).
    let replayOnboarding: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Profile") {
                    TextField("Your name", text: $vm.name)
                        .textContentType(.givenName)
                        .submitLabel(.done)
                        .onChange(of: vm.name) { vm.persistName() }
                }

                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Reward per unit")
                            Spacer()
                            Text(vm.rewardSummary)
                                .foregroundStyle(OnboardingTheme.accent)
                                .monospacedDigit()
                                .contentTransition(.numericText(value: Double(vm.secondsPerUnitInt)))
                        }
                        Slider(
                            value: $vm.rewardIndex,
                            in: 0...SettingsViewModel.maxRewardIndex,
                            step: 1
                        )
                        .tint(OnboardingTheme.accent)
                        .sensoryFeedback(.selection, trigger: vm.rewardIndex)
                        .onChange(of: vm.rewardIndex) { vm.persistReward() }
                        HStack {
                            Text("1s").font(.caption2).foregroundStyle(.secondary)
                            Spacer()
                            Text("2 min").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Rewards")
                } footer: {
                    Text("Screen time earned for each passage you read. Lower = harder to earn; higher = more generous. Default is 60 seconds.")
                }

                Section {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(AppAppearance.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("Choose Light or Dark, or follow your device's System setting.")
                }

                Section {
                    Toggle("Bionic reading", isOn: $bionicReading)
                    if bionicReading {
                        Text(BionicText.attributed(
                            "Bionic reading bolds the start of each word to guide your eyes.",
                            boldFont: BionicText.boldFont(textStyle: .subheadline)))
                            .font(.system(.subheadline, design: .serif))
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Reading")
                } footer: {
                    Text("Bolds the first few letters of each word as fixation points, which some readers find faster and easier to focus on. Applies to the reader.")
                }

                Section {
                    HStack {
                        Text("Screen Time access")
                        Spacer()
                        Text(vm.authStatusText)
                            .foregroundStyle(vm.authorized ? OnboardingTheme.accent : .secondary)
                    }
                    if !vm.authorized {
                        Button("Allow Screen Time access") {
                            Task { await vm.requestAuthorization() }
                        }
                    }
                    Button {
                        vm.presentPicker = true
                    } label: {
                        HStack {
                            Text("Choose apps to block").foregroundStyle(.primary)
                            Spacer()
                            Text(vm.selectionSummary).foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!vm.authorized)
                } header: {
                    Text("Apps to block")
                } footer: {
                    Text("Pick the apps to lock until you've read enough to earn time. Your choice is private — bookrot only receives opaque tokens, never your app list.")
                }

                Section {
                    HStack {
                        // The label is the easter egg: tap it 5× to reveal the
                        // hidden Developer section. It has its own tap gesture so
                        // tapping the text does not flip the switch (only the
                        // switch itself toggles).
                        Text("Reset balance at midnight")
                            .contentShape(Rectangle())
                            .onTapGesture { registerSecretTap() }
                        Spacer()
                        Toggle("", isOn: $vm.resetAtMidnight)
                            .labelsHidden()
                            .onChange(of: vm.resetAtMidnight) { vm.persistResetAtMidnight() }
                    }
                } header: {
                    Text("Earning")
                } footer: {
                    Text("When on, any unspent screen time is cleared at the start of each day.")
                }

                Section {
                    HStack {
                        Text("Status")
                        Spacer()
                        Text(store.isEntitled ? "Active" : "Inactive")
                            .foregroundStyle(store.isEntitled ? OnboardingTheme.accent : .secondary)
                    }
                    Button("Restore Purchases") {
                        Task { await store.restore() }
                    }
                    .disabled(store.isWorking)
                    Button("Customer Center") { showCustomerCenter = true }
                        .disabled(store.configurationError != nil)
                    Button("Manage Subscription") { showManageSubscriptions = true }
                    Link("Terms of Use", destination: AppConfig.termsOfUseURL)
                    Link("Privacy Policy", destination: AppConfig.privacyPolicyURL)
                } header: {
                    Text("Subscription")
                }

                Section {
                    Button("Contact support") { contactSupport() }
                } header: {
                    Text("Support")
                } footer: {
                    Text("Questions or trouble? Email us at \(AppConfig.supportEmail).")
                }

                if devToolsUnlocked {
                    Section {
                        HStack {
                            Text("Balance")
                            Spacer()
                            Text(vm.balanceText)
                                .foregroundStyle(OnboardingTheme.accent)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        }
                        Button("Add 5 minutes") { vm.addMinutes(5) }
                        Button("Add 1 minute") { vm.addMinutes(1) }
                        Button("Set balance to 0", role: .destructive) { vm.zeroBalance() }
                        Button("Spend 15-min block (unshield)") { vm.spendQuickBlock() }
                        Button("Shield now") { vm.shieldNow() }
                        NavigationLink("App Group probe") { ContentView() }
                        Button("Replay onboarding", role: .destructive, action: replayOnboarding)
                        Button("Hide developer tools", role: .destructive) {
                            devToolsUnlocked = false
                            secretTaps = 0
                        }
                    } header: {
                        Text("Developer")
                    } footer: {
                        Text("Manual controls for testing the earn / burn-down loop. Shielding only takes effect on a physical device.")
                    }
                }
            }
            .navigationTitle("Settings")
            .manageSubscriptionsSheet(isPresented: $showManageSubscriptions)
            .sheet(isPresented: $showCustomerCenter, onDismiss: {
                Task { await store.refreshEntitlements() }
            }) {
                CustomerCenterView()
                    .onCustomerCenterRestoreCompleted { info in store.restored(info) }
                    .onCustomerCenterRestoreFailed { error in store.report(error) }
            }
            .familyActivityPicker(isPresented: $vm.presentPicker, selection: $vm.selection)
            .onChange(of: vm.selection) { vm.persistSelection() }
            .onAppear { vm.refresh() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { vm.refresh() }
            }
            .sensoryFeedback(.success, trigger: devToolsUnlocked)
        }
    }

    /// Counts taps toward the 5-tap easter egg, which toggles developer mode on
    /// or off (showing/hiding the Developer section and the long-title test book).
    private func registerSecretTap() {
        secretTaps += 1
        if secretTaps >= 5 {
            devToolsUnlocked.toggle()
            secretTaps = 0
        }
    }

    /// Opens a prefilled support email with app + device diagnostics in the body.
    private func contactSupport() {
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        let device = UIDevice.current
        let body = """


        —
        bookrot \(appVersion) (\(build))
        \(device.systemName) \(device.systemVersion)
        """
        let subject = "bookrot support"
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = AppConfig.supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body),
        ]
        if let url = components.url {
            openURL(url)
        }
    }
}

#Preview {
    SettingsView(replayOnboarding: {})
        .environment(SubscriptionStore())
}
