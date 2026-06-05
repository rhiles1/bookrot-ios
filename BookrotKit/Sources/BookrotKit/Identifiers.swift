import Foundation

/// Bundle IDs and Screen Time activity/event names in one place so the app and
/// extensions never disagree on a string literal.
public enum Identifiers {
    public static let app = "talos.bookrot"
    public static let monitorExtension = "talos.bookrot.bookrotMonitor"
    public static let shieldExtension = "talos.bookrot.bookrotShield"
    public static let shieldActionExtension = "talos.bookrot.bookrotShieldAction"

    /// The single DeviceActivity monitoring session used for the burn-down loop (M2).
    public static let grantActivityName = "grant"

    /// Pre-armed threshold event name for the k-th minute of a grant session (M2).
    public static func tickEventName(_ minute: Int) -> String { "tick.\(minute)" }

    /// Parses the minute index back out of a "tick.k" event name. Returns nil if it doesn't match.
    public static func minute(fromTickEventName name: String) -> Int? {
        guard name.hasPrefix("tick.") else { return nil }
        return Int(name.dropFirst("tick.".count))
    }
}
