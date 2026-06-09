import Foundation

/// The persisted earn/spend ledger. Stored (Codable) in the App Group so the
/// app and extensions all read the same values. `LedgerController` (M1) is the
/// only thing allowed to mutate it.
public struct LedgerState: Codable, Equatable {
    /// Banked time. May hold a sub-minute remainder under the hood.
    public var balanceSeconds: Int

    /// Whether the chosen apps are currently shielded.
    public var isShielded: Bool

    /// Wall-clock end of the active prepaid unlock block. `nil` when no block is
    /// running (apps shielded). The minutes are debited up front when a block
    /// starts, so this is purely the re-shield deadline — the balance never drifts.
    public var grantExpiresAt: Date?

    /// If true, the balance zeroes on the first foreground/interval of a new day.
    public var resetAtMidnight: Bool

    /// "yyyy-MM-dd" of the last reset, used to detect day rollover.
    public var lastResetDay: String

    public init(balanceSeconds: Int = 0,
                isShielded: Bool = true,
                grantExpiresAt: Date? = nil,
                resetAtMidnight: Bool = false,
                lastResetDay: String = "") {
        self.balanceSeconds = balanceSeconds
        self.isShielded = isShielded
        self.grantExpiresAt = grantExpiresAt
        self.resetAtMidnight = resetAtMidnight
        self.lastResetDay = lastResetDay
    }

    /// Minutes the UI may show / spend. Floors; nothing is spendable below 1:00.
    public var spendableMinutes: Int { max(0, balanceSeconds / 60) }

    /// A grant is only possible when at least one full minute is banked.
    public var isSpendable: Bool { balanceSeconds >= 60 }

    /// Whole minutes remaining in the active block (rounded up), or `nil` when
    /// no block is running. Used by the UI to show "~X min left".
    public func minutesRemaining(now: Date = Date()) -> Int? {
        guard let expiry = grantExpiresAt else { return nil }
        let secs = expiry.timeIntervalSince(now)
        guard secs > 0 else { return 0 }
        return Int((secs / 60).rounded(.up))
    }

    /// Whole-minute balance for display, e.g. "0 min", "1 min", "15 min".
    /// The app shows whole minutes only — never an `mm:ss` clock.
    public var balanceMinutesText: String { LedgerState.minutesText(spendableMinutes) }

    /// Formats a whole-minute count for display using the compact "min" unit.
    public static func minutesText(_ minutes: Int) -> String {
        let m = max(0, minutes)
        return "\(m) min"
    }
}
