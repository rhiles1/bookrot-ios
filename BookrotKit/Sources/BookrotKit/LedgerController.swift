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
            s.grantExpiresAt = nil
            s.isShielded = true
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

    /// Spends a prepaid block: debits `min(requested, affordable)` whole minutes
    /// up front, records the wall-clock expiry, and unshields. The minutes are
    /// committed immediately so the balance can never drift or go negative even
    /// if the re-shield fires late — the user just gets the time they paid for.
    ///
    /// Returns the granted block (clamped to the balance) or `nil` when nothing
    /// is spendable (< 1:00 banked, or a non-positive request).
    @discardableResult
    public func spend(minutes requested: Int, now: Date? = nil) -> SpendResult? {
        var s = store.load()
        let affordable = s.balanceSeconds / 60
        let m = min(max(0, requested), affordable)
        guard m >= 1 else { return nil }
        let start = now ?? self.now()
        s.balanceSeconds -= m * 60
        s.grantExpiresAt = start.addingTimeInterval(TimeInterval(m * 60))
        s.isShielded = false
        store.save(s)
        return SpendResult(minutes: m, expiresAt: s.grantExpiresAt!)
    }

    /// Ends the active block now: clears the expiry and re-shields. Idempotent.
    @discardableResult
    public func endBlock() -> LedgerState {
        var s = store.load()
        s.grantExpiresAt = nil
        s.isShielded = true
        store.save(s)
        return s
    }

    /// Re-shields if the active block's wall-clock deadline has passed. Returns
    /// true when it expired (caller should apply the system shield). Used as a
    /// fail-safe on app foreground in case the monitor's end event was missed.
    @discardableResult
    public func expireIfElapsed(now: Date? = nil) -> Bool {
        var s = store.load()
        guard let expiry = s.grantExpiresAt else { return false }
        guard (now ?? self.now()) >= expiry else { return false }
        s.grantExpiresAt = nil
        s.isShielded = true
        store.save(s)
        return true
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
        s.grantExpiresAt = nil
        s.isShielded = true
        store.save(s)
        return s
    }

    /// "yyyy-MM-dd" key for the local calendar day of `date`.
    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// The granted prepaid block returned by `spend(minutes:)`.
public struct SpendResult: Equatable {
    /// Whole minutes actually granted (the request clamped to the balance).
    public let minutes: Int
    /// Wall-clock instant the block ends and the apps re-shield.
    public let expiresAt: Date

    public init(minutes: Int, expiresAt: Date) {
        self.minutes = minutes
        self.expiresAt = expiresAt
    }
}
