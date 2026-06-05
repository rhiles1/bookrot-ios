import Foundation

/// Tracks the two-step shield button behaviour, shared (via the App Group)
/// between the shield-action extension (which records presses and decides the
/// response) and the shield-configuration extension (which reflects the state
/// in the block screen's copy on reload).
///
/// First press of the primary button → `.nudge` (post a notification that opens
/// bookrot, keep the shield up). A second press within `windowSeconds` →
/// `.close` (return the user to the Home Screen). The counter self-resets after
/// the window so a later visit starts fresh.
public enum ShieldInteraction {
    private static let countKey = "shield.pressCount"
    private static let lastKey = "shield.lastPressAt"

    /// How long the "first press" stays armed before a fresh visit resets it.
    public static let windowSeconds: TimeInterval = 120

    public enum Step: Equatable {
        /// First press: nudge the user (notification) and keep the shield up.
        case nudge
        /// Second press within the window: close the app.
        case close
    }

    /// Records a primary-button press and returns what the shield should do.
    @discardableResult
    public static func registerPrimaryPress(now: Date = Date()) -> Step {
        let d = AppGroup.defaults
        let nowTI = now.timeIntervalSinceReferenceDate
        let last = d.double(forKey: lastKey)
        var count = d.integer(forKey: countKey)
        if last == 0 || nowTI - last > windowSeconds { count = 0 }

        count += 1
        d.set(nowTI, forKey: lastKey)

        if count >= 2 {
            d.set(0, forKey: countKey)
            return .close
        } else {
            d.set(count, forKey: countKey)
            return .nudge
        }
    }

    /// True when the user has been nudged (one press) and is within the window —
    /// lets the configuration extension show "press again to close" copy.
    public static func awaitingSecondPress(now: Date = Date()) -> Bool {
        let d = AppGroup.defaults
        let last = d.double(forKey: lastKey)
        guard last != 0 else { return false }
        return d.integer(forKey: countKey) >= 1
            && now.timeIntervalSinceReferenceDate - last <= windowSeconds
    }

    /// Clears the press state (e.g. when a grant unshields the apps).
    public static func reset() {
        let d = AppGroup.defaults
        d.set(0, forKey: countKey)
        d.removeObject(forKey: lastKey)
    }
}
