import SwiftUI
import BookrotKit

struct SettingsView: View {
    @State private var vm = SettingsViewModel()
    @AppStorage("settings.showDebugTab") private var showDebugTab = false
    @AppStorage("settings.bionicReading") private var bionicReading = false
    @AppStorage("settings.bionicStrength") private var bionicStrength = 0.6
    @AppStorage("settings.appearance") private var appearance: AppAppearance = .system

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
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Bold strength")
                                Spacer()
                                Text("\(Int((bionicStrength * 100).rounded()))%")
                                    .foregroundStyle(OnboardingTheme.accent)
                                    .monospacedDigit()
                            }
                            Slider(value: $bionicStrength, in: 0...1)
                                .tint(OnboardingTheme.accent)
                                .sensoryFeedback(.selection, trigger: Int((bionicStrength * 20).rounded()))
                        }
                        .padding(.vertical, 2)

                        Text(BionicText.attributed(
                            "Bionic reading bolds the start of each word to guide your eyes.",
                            ratio: BionicText.ratio(forStrength: bionicStrength),
                            boldFont: .system(.subheadline, design: .serif,
                                              weight: BionicText.weight(forStrength: bionicStrength))))
                            .font(.system(.subheadline, design: .serif))
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Reading")
                } footer: {
                    Text("Bolds the first few letters of each word as fixation points, which some readers find faster and easier to focus on. Drag Bold strength to taste. Applies to the reader.")
                }

                Section {
                    ForEach(vm.appOptions, id: \.self) { app in
                        Button {
                            vm.toggleBlockedApp(app)
                        } label: {
                            HStack {
                                Text(app).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: vm.blockedApps.contains(app) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(vm.blockedApps.contains(app) ? OnboardingTheme.accent : .secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Apps to block")
                } footer: {
                    Text("Mock for now. Real blocking turns on once Screen Time access and the Family Controls entitlement are active (M2).")
                }

                Section {
                    Toggle("Reset balance at midnight", isOn: $vm.resetAtMidnight)
                        .onChange(of: vm.resetAtMidnight) { vm.persistResetAtMidnight() }
                } header: {
                    Text("Earning")
                } footer: {
                    Text("When on, any unspent screen time is cleared at the start of each day.")
                }

                Section {
                    Toggle("Show debug tab", isOn: $showDebugTab)
                    Button("Replay onboarding", role: .destructive, action: replayOnboarding)
                } header: {
                    Text("Developer")
                } footer: {
                    Text("The debug tab exposes the App Group probe and other diagnostics.")
                }
            }
            .navigationTitle("Settings")
        }
    }
}

#Preview {
    SettingsView(replayOnboarding: {})
}
