import Foundation

/// Bundle IDs and Screen Time activity/event names in one place so the app and
/// extensions never disagree on a string literal.
public enum Identifiers {
    public static let app = "talos.bookrot"
    public static let monitorExtension = "talos.bookrot.bookrotMonitor"
    public static let shieldExtension = "talos.bookrot.bookrotShield"
    public static let shieldActionExtension = "talos.bookrot.bookrotShieldAction"

    /// The single DeviceActivity monitoring session used for the prepaid-block
    /// burn-down loop.
    public static let grantActivityName = "grant"

    /// Usage-threshold event name for a sub-15-minute block (wall-clock blocks
    /// >= 15 min use the schedule's interval end instead, so they need no event).
    public static let blockEventName = "block"
}
