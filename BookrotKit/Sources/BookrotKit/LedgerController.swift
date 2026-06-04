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

    /// "yyyy-MM-dd" key for the local calendar day of `date`.
    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
