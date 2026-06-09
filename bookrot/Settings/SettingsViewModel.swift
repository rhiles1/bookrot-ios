import SwiftUI
import BookrotKit
import FamilyControls

@MainActor
@Observable
final class SettingsViewModel {
    var name: String
    /// Index into `rewardOptions`; the reward slider snaps to these discrete
    /// stops (and ticks once per stop) rather than every whole second.
    var rewardIndex: Double
    var resetAtMidnight: Bool

    /// The real Family Controls app selection (opaque tokens). Bound to the
    /// `FamilyActivityPicker`; persisted to the App Group on change.
    var selection: FamilyActivitySelection
    var presentPicker = false
    private(set) var authorized: Bool
    /// Spendable balance, surfaced read-only in the Developer section.
    private(set) var balanceText: String

    @ObservationIgnored private let ledger = LedgerController()

    /// Discrete reward stops, in seconds: 1, 15, 30, 45, 1 min, 2 min.
    static let rewardOptions = [1, 15, 30, 45, 60, 120]
    static var maxRewardIndex: Double { Double(rewardOptions.count - 1) }

    init() {
        let answers = OnboardingStore.loadAnswers()
        name = answers.name
        rewardIndex = Double(Self.nearestIndex(for: SharedStore.loadEarnSettings().secondsPerUnit))
        resetAtMidnight = ledger.state.resetAtMidnight
        selection = FamilySelectionStore.load() ?? FamilyActivitySelection()
        authorized = ScreenTimeController.isAuthorized
        balanceText = ledger.state.balanceMinutesText
    }

    /// Re-reads live state that can change outside this view (Screen Time
    /// authorization granted in a system sheet, balance burned down by the
    /// monitor extension). Call on appear and when the app returns to the
    /// foreground so the UI never shows a stale "Not allowed".
    func refresh() {
        authorized = ScreenTimeController.isAuthorized
        balanceText = ledger.state.balanceMinutesText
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

    func persistResetAtMidnight() {
        ledger.setResetAtMidnight(resetAtMidnight)
    }

    // MARK: Screen Time

    var authStatusText: String { authorized ? "Allowed" : "Not allowed" }

    /// Human-readable summary of what's selected, e.g. "3 apps, 1 category".
    var selectionSummary: String {
        let apps = selection.applicationTokens.count
        let cats = selection.categoryTokens.count
        guard apps + cats > 0 else { return "None" }
        var parts: [String] = []
        if apps > 0 { parts.append("\(apps) app\(apps == 1 ? "" : "s")") }
        if cats > 0 { parts.append("\(cats) categor\(cats == 1 ? "y" : "ies")") }
        return parts.joined(separator: ", ")
    }

    func requestAuthorization() async {
        _ = await ScreenTimeController.requestAuthorization()
        authorized = ScreenTimeController.isAuthorized
        // The block screen nudges the user via a local notification, so make sure
        // bookrot has notification permission once Screen Time is set up.
        await PermissionsManager.requestNotifications()
    }

    /// Persists the chosen apps to the App Group and reconciles the shield so the
    /// new selection takes effect immediately.
    func persistSelection() {
        FamilySelectionStore.save(selection)
        ScreenTimeController.reconcile()
    }

    // MARK: Developer admin

    /// Adds (or, with a negative value, removes) whole minutes, then reconciles
    /// the shield so newly-earned time unlocks the apps right away.
    func addMinutes(_ minutes: Int) {
        ledger.addMinutes(minutes)
        ScreenTimeController.reconcile()
        refresh()
    }

    /// Zeroes the balance and re-shields immediately.
    func zeroBalance() {
        ledger.setBalanceSeconds(0)
        ScreenTimeController.shieldNow()
        refresh()
    }

    func spendQuickBlock() {
        _ = ScreenTimeController.spend(minutes: ScreenTimeController.quickUnlockMinutes)
        refresh()
    }

    func shieldNow() {
        ScreenTimeController.shieldNow()
        refresh()
    }
}
