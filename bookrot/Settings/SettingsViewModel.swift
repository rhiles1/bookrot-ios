import SwiftUI
import BookrotKit

@MainActor
@Observable
final class SettingsViewModel {
    var name: String
    /// Index into `rewardOptions`; the reward slider snaps to these discrete
    /// stops (and ticks once per stop) rather than every whole second.
    var rewardIndex: Double
    var blockedApps: Set<String>
    var resetAtMidnight: Bool

    @ObservationIgnored private let ledger = LedgerController()

    /// Discrete reward stops, in seconds: 1, 15, 30, 45, 1 min, 2 min.
    static let rewardOptions = [1, 15, 30, 45, 60, 120]
    static var maxRewardIndex: Double { Double(rewardOptions.count - 1) }

    /// Apps offered in the mock blocker (reuses the onboarding app list).
    let appOptions = OnboardingContent.apps

    init() {
        let answers = OnboardingStore.loadAnswers()
        name = answers.name
        rewardIndex = Double(Self.nearestIndex(for: SharedStore.loadEarnSettings().secondsPerUnit))
        blockedApps = SettingsStore.loadBlockedApps()
        resetAtMidnight = ledger.state.resetAtMidnight
    }

    private static func nearestIndex(for seconds: Int) -> Int {
        if let exact = rewardOptions.firstIndex(of: seconds) { return exact }
        var best = 0, bestDelta = Int.max
        for (i, v) in rewardOptions.enumerated() where abs(v - seconds) < bestDelta {
            bestDelta = abs(v - seconds); best = i
        }
        return best
    }

    var secondsPerUnitInt: Int {
        let i = min(max(Int(rewardIndex.rounded()), 0), Self.rewardOptions.count - 1)
        return Self.rewardOptions[i]
    }

    var rewardSummary: String { Self.label(forSeconds: secondsPerUnitInt) + " / unit" }

    static func label(forSeconds s: Int) -> String {
        switch s {
        case 1: return "1 second"
        case 60: return "1 minute"
        default:
            return s % 60 == 0 ? "\(s / 60) minutes" : "\(s) seconds"
        }
    }

    // MARK: Persistence

    func persistName() {
        var answers = OnboardingStore.loadAnswers()
        answers.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        OnboardingStore.saveAnswers(answers)
    }

    func persistReward() {
        var settings = SharedStore.loadEarnSettings()
        settings.secondsPerUnit = secondsPerUnitInt
        SharedStore.saveEarnSettings(settings)
    }

    func toggleBlockedApp(_ app: String) {
        if blockedApps.contains(app) { blockedApps.remove(app) } else { blockedApps.insert(app) }
        SettingsStore.saveBlockedApps(blockedApps)
    }

    func persistResetAtMidnight() {
        ledger.setResetAtMidnight(resetAtMidnight)
    }
}
