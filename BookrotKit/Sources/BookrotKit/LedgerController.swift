import Foundation

/// Abstraction over where the ledger is persisted, so `LedgerController` can be
/// unit-tested without touching the real App Group UserDefaults.
public protocol LedgerStore {
    func load() -> LedgerState
    func save(_ state: LedgerState)
}

/// Production store: reads/writes the ledger in the shared App Group.
public struct SharedLedgerStore: LedgerStore {
    public init() {}
    public func load() -> LedgerState { SharedStore.loadLedger() }
    public func save(_ state: LedgerState) { SharedStore.saveLedger(state) }
}

/// The single mutator of `LedgerState`. Nothing else writes the ledger.
///
/// All dependencies are injectable so the controller is deterministically
/// testable: the persistence store, the earn settings source, the clock, and
/// the calendar used for the midnight-reset day comparison.
public final class LedgerController {
    private let store: LedgerStore
    private let settingsProvider: () -> EarnSettings
    private let now: () -> Date
    private let calendar: Calendar

    public init(store: LedgerStore = SharedLedgerStore(),
                settingsProvider: @escaping () -> EarnSettings = { SharedStore.loadEarnSettings() },
                now: @escaping () -> Date = Date.init,
                calendar: Calendar = .current) {
        self.store = store
        self.settingsProvider = settingsProvider
        self.now = now
        self.calendar = calendar
    }

    /// Current persisted ledger.
    public var state: LedgerState { store.load() }

    /// Credits `units * secondsPerUnit` to the balance. No-op for non-positive units.
    @discardableResult
    public func credit(units: Int) -> LedgerState {
        var s = store.load()
        guard units > 0 else { return s }
        let perUnit = max(0, settingsProvider().secondsPerUnit)
        s.balanceSeconds += units * perUnit
        store.save(s)
        return s
    }

    /// Reverses a credit: subtracts `units * secondsPerUnit`, clamped at zero.
    /// Used when the reader un-selects a unit. No-op for non-positive units.
    @discardableResult
    public func debit(units: Int) -> LedgerState {
        var s = store.load()
        guard units > 0 else { return s }
        let perUnit = max(0, settingsProvider().secondsPerUnit)
        s.balanceSeconds = max(0, s.balanceSeconds - units * perUnit)
        store.save(s)
        return s
    }

    /// Applies the midnight reset rule. Call on app foreground and at the
    /// monitor's `intervalDidStart`. Only zeroes the balance when the reset is
    /// enabled AND the calendar day has changed since the last reset. The
    /// current day is always recorded so toggling the setting on mid-day does
    /// not trigger a surprise wipe.
    @discardableResult
    public func applyMidnightResetIfNeeded() -> LedgerState {
        var s = store.load()
        let today = Self.dayKey(now(), calendar: calendar)
        guard s.lastResetDay != today else { return s }

        if s.resetAtMidnight {
            s.balanceSeconds = 0
            s.sessionStartBalanceSeconds = nil
        }
        s.lastResetDay = today
        store.save(s)
        return s
    }

    /// Enables/disables the midnight reset. The only sanctioned way to change
    /// this flag (the controller is the sole ledger mutator).
    @discardableResult
    public func setResetAtMidnight(_ enabled: Bool) -> LedgerState {
        var s = store.load()
        s.resetAtMidnight = enabled
        store.save(s)
        return s
    }

    // MARK: - Grant (burn-down) session — M2 core math
    //
    // These are pure, host-testable. The iOS-only Screen Time orchestration
    // (DeviceActivity / ManagedSettings / FamilyControls) lives in
    // `ScreenTimeController` and calls into these so the accounting is verified
    // by unit tests rather than only on device.

    /// Records the shield state. Sole sanctioned mutator of `isShielded`.
    @discardableResult
    public func setShielded(_ shielded: Bool) -> LedgerState {
        var s = store.load()
        s.isShielded = shielded
        store.save(s)
        return s
    }

    /// Begins a burn-down session: snapshots the current balance, marks the apps
    /// unshielded, and returns the cumulative minute thresholds (1…N) to pre-arm
    /// as `DeviceActivityEvent`s, where `N = min(floor(balance/60), 19)`.
    ///
    /// Returns `nil` when nothing is spendable (< 1:00 banked) — the caller
    /// should keep the apps shielded in that case.
    @discardableResult
    public func beginGrantSession() -> GrantPlan? {
        var s = store.load()
        guard s.balanceSeconds >= 60 else { return nil }
        let n = min(s.balanceSeconds / 60, GrantPlan.maxThresholds)
        guard n >= 1 else { return nil }
        s.sessionStartBalanceSeconds = s.balanceSeconds
        s.isShielded = false
        store.save(s)
        return GrantPlan(thresholdsMinutes: Array(1...n))
    }

    /// Applies a `tick.k` threshold event from the monitor: recomputes the
    /// balance from `sessionStartBalanceSeconds` (never decrements blindly, since
    /// recent iOS can fire ticks early), and decides whether to re-shield.
    ///
    /// Re-shields when the remaining balance drops below 1:00 or the session
    /// reaches the pre-armed cap (k == 19). Recomputing from the session start
    /// also makes partial usage correct: if the user only used 3 of 5 granted
    /// minutes, only ticks 1–3 fire and the balance reflects exactly that.
    @discardableResult
    public func applyTick(minute k: Int) -> TickResult {
        var s = store.load()
        let start = s.sessionStartBalanceSeconds ?? s.balanceSeconds
        s.balanceSeconds = max(0, start - max(0, k) * 60)
        var shouldShield = false
        if s.balanceSeconds < 60 || k >= GrantPlan.maxThresholds {
            shouldShield = true
            s.isShielded = true
            s.sessionStartBalanceSeconds = nil
        }
        store.save(s)
        return TickResult(state: s, shouldShield: shouldShield)
    }

    /// Admin: add (or, with a negative value, remove) whole minutes directly,
    /// independent of `secondsPerUnit`. Clamped at zero. Used by the developer
    /// controls in Settings to drive the balance for testing the burn-down loop.
    @discardableResult
    public func addMinutes(_ minutes: Int) -> LedgerState {
        var s = store.load()
        s.balanceSeconds = max(0, s.balanceSeconds + minutes * 60)
        store.save(s)
        return s
    }

    /// Admin: set the balance to an exact number of seconds (clamped at zero) and
    /// clear any in-flight session. Used by the "Set balance to 0" control.
    @discardableResult
    public func setBalanceSeconds(_ seconds: Int) -> LedgerState {
        var s = store.load()
        s.balanceSeconds = max(0, seconds)
        s.sessionStartBalanceSeconds = nil
        store.save(s)
        return s
    }

    /// "yyyy-MM-dd" key for the local calendar day of `date`.
    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// The pre-armed threshold plan returned by `beginGrantSession()`.
public struct GrantPlan: Equatable {
    /// Cumulative minute thresholds to arm as events: [1, 2, … N].
    public let thresholdsMinutes: [Int]

    /// iOS caps a single monitoring session at ~20 concurrent events; we arm at
    /// most 19 minute-thresholds in one grant and re-arm from the app for more.
    public static let maxThresholds = 19

    public init(thresholdsMinutes: [Int]) {
        self.thresholdsMinutes = thresholdsMinutes
    }
}

/// Outcome of applying a `tick.k` event to the ledger.
public struct TickResult: Equatable {
    public let state: LedgerState
    /// True when the caller should (re)shield the chosen apps now.
    public let shouldShield: Bool

    public init(state: LedgerState, shouldShield: Bool) {
        self.state = state
        self.shouldShield = shouldShield
    }
}
