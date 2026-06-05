import SwiftUI
import BookrotKit
import FamilyControls

struct OnboardingContainerView: View {
    @State private var vm: OnboardingViewModel
    @State private var working = false
    @Environment(SubscriptionStore.self) private var store

    init(onComplete: @escaping () -> Void) {
        _vm = State(wrappedValue: OnboardingViewModel(onComplete: onComplete))
    }

    var body: some View {
        VStack(spacing: 16) {
            header
            currentStep
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(vm.index)
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            PrimaryButton(title: ctaTitle, enabled: vm.canContinue && !working && !store.isWorking) {
                handleContinue()
            }
        }
        .padding(OnboardingTheme.screenPadding)
    }

    /// The paywall step's CTA reflects the real trial/subscribe state.
    private var ctaTitle: String {
        guard vm.step == .paywall else { return vm.continueTitle }
        if working || store.isWorking { return "Please wait…" }
        if store.isEntitled { return "Start reading" }
        return store.showsFreeTrial(for: vm.selectedTier) ? "Start 7-day free trial" : "Subscribe"
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                vm.back()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundStyle(vm.isFirst ? .clear : .secondary)
            }
            .disabled(vm.isFirst)

            OnboardingProgressBar(progress: vm.progress)
        }
    }

    @ViewBuilder
    private var currentStep: some View {
        switch vm.step {
        case .welcome:
            WelcomeScreen()
        case .whatIsBookrot:
            WhatIsBookrotScreen()
        case .name:
            NameScreen(name: $vm.answers.name)
        case .goals:
            MultiSelectScreen(title: "What are you hoping for?",
                              subtitle: "Pick all that apply.",
                              options: OnboardingContent.goals,
                              isSelected: { vm.answers.goals.contains($0) },
                              toggle: { vm.toggle($0, in: \.goals) })
        case .hours:
            SliderScreen(title: "How long are you on your phone each day?",
                         subtitle: "A rough estimate is fine.",
                         value: $vm.answers.hoursOnPhonePerDay,
                         range: 1...12, step: 0.5,
                         unit: "hours")
        case .reading:
            SliderScreen(title: "How much do you read now?",
                         subtitle: "On an average day.",
                         value: $vm.answers.currentReadingMinutesPerDay,
                         range: 0...180, step: 5,
                         unit: "min/day")
        case .howItWorks:
            HowItWorksScreen()
        case .apps:
            MultiSelectScreen(title: "What's pulling you in?",
                              subtitle: "Pick all that apply.",
                              options: OnboardingContent.apps,
                              isSelected: { vm.answers.distractingApps.contains($0) },
                              toggle: { vm.toggle($0, in: \.distractingApps) })
        case .reason:
            MultiSelectScreen(title: "Why is it hard to put down?",
                              subtitle: "Pick all that apply.",
                              options: OnboardingContent.reasons,
                              isSelected: { vm.answers.reasonsHardToQuit.contains($0) },
                              toggle: { vm.toggle($0, in: \.reasonsHardToQuit) })
        case .feeling:
            MultiSelectScreen(title: "How does it leave you feeling?",
                              subtitle: "Pick all that apply.",
                              options: OnboardingContent.feelings,
                              isSelected: { vm.answers.feelings.contains($0) },
                              toggle: { vm.toggle($0, in: \.feelings) })
        case .projection:
            ProjectionScreen(hoursPerDay: vm.answers.hoursOnPhonePerDay)
        case .tried:
            MultiSelectScreen(title: "What have you already tried?",
                              subtitle: "Pick all that apply.",
                              options: OnboardingContent.tried,
                              isSelected: { vm.answers.tried.contains($0) },
                              toggle: { vm.toggle($0, in: \.tried) })
        case .socialProof:
            SocialProofScreen()
        case .bookGoodNews:
            BookGoodNewsScreen(hoursPerDay: vm.answers.hoursOnPhonePerDay)
        case .science:
            ScienceScreen()
        case .screenTimePermission:
            OnboardingHero(
                systemImage: "hourglass",
                title: "Allow Screen Time access",
                message: "bookrot uses Screen Time to lock your chosen apps until you've earned minutes by reading.",
                footnote: AppConfig.screenTimeAvailable ? nil
                    : "Setup finishes once the build has the Family Controls entitlement. For now, tap Continue."
            )
        case .appPicker:
            if AppConfig.screenTimeAvailable {
                OnboardingHero(
                    systemImage: "apps.iphone",
                    title: "Choose apps to lock",
                    message: "Pick the apps that stay locked until you read. Your choice is private — bookrot only receives opaque tokens.",
                    extra: {
                        Button {
                            vm.presentAppPicker = true
                        } label: {
                            Text(vm.appSelectionSummary)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(OnboardingTheme.accent)
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity)
                                .background(
                                    RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
                                        .stroke(OnboardingTheme.accent.opacity(0.5), lineWidth: 1.5)
                                )
                        }
                    }
                )
                .familyActivityPicker(isPresented: $vm.presentAppPicker, selection: $vm.appSelection)
                .onChange(of: vm.appSelection) { vm.persistAppSelection() }
            } else {
                OnboardingHero(
                    systemImage: "apps.iphone",
                    title: "Choose apps to lock",
                    message: "Next you'll pick which apps stay locked until you read.",
                    footnote: "The app picker needs the Family Controls entitlement. We'll enable this step on device soon."
                )
            }
        case .notificationsPermission:
            OnboardingHero(
                systemImage: "bell.badge",
                title: "Stay on track",
                message: "Get gentle reminders to read and unlock your apps."
            )
        case .paywall:
            PaywallScreen(selectedTier: $vm.selectedTier)
        }
    }

    private func handleContinue() {
        switch vm.step {
        case .notificationsPermission:
            working = true
            Task {
                await PermissionsManager.requestNotifications()
                working = false
                vm.advance()
            }
        case .screenTimePermission:
            working = true
            Task {
                await PermissionsManager.requestScreenTimeIfAvailable()
                working = false
                vm.advance()
            }
        case .paywall:
            // Already unlocked (e.g. restored) — just finish onboarding.
            if store.isEntitled { vm.advance(); return }
            working = true
            Task {
                let purchased = await store.purchase(tier: vm.selectedTier)
                working = false
                if purchased { vm.advance() }
            }
        default:
            vm.advance()
        }
    }
}
