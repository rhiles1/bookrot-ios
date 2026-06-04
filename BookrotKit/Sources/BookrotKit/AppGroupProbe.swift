import Foundation

/// A tiny round-trip probe used to satisfy the M0 acceptance bullet:
/// "the app can write a value to the App Group and an extension can read it back."
///
/// Flow: the app calls `writeFromApp()`, an extension calls `echoFromExtension()`
/// on a lifecycle hook, then the app reads `lastEcho()` and confirms the token
/// round-tripped through the shared container.
public enum AppGroupProbe {
    private enum Keys {
        static let appWrite = "probe.app.write"
        static let extEcho = "probe.ext.echo"
    }

    /// App side: write a fresh token. Returns the token written.
    @discardableResult
    public static func writeFromApp() -> String {
        let token = UUID().uuidString
        AppGroup.defaults.set(token, forKey: Keys.appWrite)
        return token
    }

    public static func lastAppWrite() -> String? {
        AppGroup.defaults.string(forKey: Keys.appWrite)
    }

    /// Extension side: read the app's token and echo it back into the group.
    public static func echoFromExtension() {
        guard let token = AppGroup.defaults.string(forKey: Keys.appWrite) else { return }
        AppGroup.defaults.set("echo:\(token)", forKey: Keys.extEcho)
    }

    public static func lastEcho() -> String? {
        AppGroup.defaults.string(forKey: Keys.extEcho)
    }

    /// True when the most recent app token has been echoed back by an extension.
    public static var roundTripConfirmed: Bool {
        guard let token = lastAppWrite(), let echo = lastEcho() else { return false }
        return echo == "echo:\(token)"
    }
}
