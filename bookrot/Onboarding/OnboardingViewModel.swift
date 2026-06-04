import SwiftUI
import BookrotKit

@MainActor
@Observable
final class OnboardingViewModel {
    var answers: OnboardingAnswers
    var selectedTier: SubscriptionTier = .yearly
    private(set) var index: Int = 0

    @ObservationIgnored let steps = OnboardingStep.allCases
    @ObservationIgnored private let onComplete: () -> Void

    init(onComplete: @escaping () -> Void) {
        self.answers = OnboardingStore.loadAnswers()
        self.onComplete = onComplete
        // Debug: jump to a step via launch arg `-onboardingStartStep N`
        // (Apple maps `-key value` launch args into the UserDefaults arg domain).
        let start = UserDefaults.standard.integer(forKey: "onboardingStartStep")
        if start > 0, start < steps.count { index = start }
    }

    var step: OnboardingStep { steps[index] }
    var progress: Double { Double(index + 1) / Double(steps.count) }
    var isFirst: Bool { index == 0 }
    var isLast: Bool { index == steps.count - 1 }

    /// Whether the current step's input is sufficient to continue.
    var canContinue: Bool {
        switch step {
        case .name:
            return !answers.name.trimmingCharacters(in: .whitespaces).isEmpty
        case .goals:
            return !answers.goals.isEmpty
        case .reason:
            return !answers.reasonsHardToQuit.isEmpty
        case .feeling:
            return !answers.feelings.isEmpty
        case .tried:
            return !answers.tried.isEmpty
        default:
            return true
        }
    }

    /// CTA label varies on a few screens.
    var continueTitle: String {
        switch step {
        case .welcome: return "Get started"
        case .paywall: return "Start reading"
        case .screenTimePermission: return AppConfig.screenTimeAvailable ? "Allow access" : "Continue"
        case .notificationsPermission: return "Enable reminders"
        default: return "Continue"
        }
    }

    func advance() {
        OnboardingStore.saveAnswers(answers)
        if isLast {
            complete()
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { index += 1 }
        }
    }

    func back() {
        guard index > 0 else { return }
        withAnimation(.easeInOut(duration: 0.25)) { index -= 1 }
    }

    private func complete() {
        OnboardingStore.saveAnswers(answers)
        OnboardingStore.isComplete = true
        onComplete()
    }

    // MARK: Selection helpers

    /// Toggle a value in any of the multi-select answer sets.
    func toggle(_ value: String, in keyPath: WritableKeyPath<OnboardingAnswers, Set<String>>) {
        if answers[keyPath: keyPath].contains(value) {
            answers[keyPath: keyPath].remove(value)
        } else {
            answers[keyPath: keyPath].insert(value)
        }
    }
}
