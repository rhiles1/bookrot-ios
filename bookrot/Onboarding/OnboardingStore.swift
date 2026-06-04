import Foundation
import BookrotKit

/// Local persistence for onboarding answers + completion flag. Onboarding data
/// is personalization-only and stays on-device (no App Group needed; extensions
/// don't read it), so this uses standard UserDefaults.
enum OnboardingStore {
    private static let answersKey = "onboarding.answers"
    private static let completeKey = "onboarding.complete"
    private static var defaults: UserDefaults { .standard }

    static func loadAnswers() -> OnboardingAnswers {
        guard let data = defaults.data(forKey: answersKey),
              let answers = try? JSONDecoder().decode(OnboardingAnswers.self, from: data) else {
            return OnboardingAnswers()
        }
        return answers
    }

    static func saveAnswers(_ answers: OnboardingAnswers) {
        guard let data = try? JSONEncoder().encode(answers) else { return }
        defaults.set(data, forKey: answersKey)
    }

    static var isComplete: Bool {
        get { defaults.bool(forKey: completeKey) }
        set { defaults.set(newValue, forKey: completeKey) }
    }

    /// Debug helper to replay onboarding.
    static func reset() {
        defaults.removeObject(forKey: answersKey)
        defaults.removeObject(forKey: completeKey)
    }
}
