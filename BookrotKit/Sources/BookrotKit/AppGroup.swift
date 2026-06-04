import Foundation

/// Single source of truth for the shared App Group container. The app and all
/// three extensions communicate only through this group (UserDefaults suite +
/// shared file container). Changing the group is a one-line edit here.
public enum AppGroup {
    public static let identifier = "group.talos.bookrot"

    /// Shared UserDefaults suite. Falls back to `.standard` if the App Group
    /// capability isn't present yet (e.g. running on a real device before the
    /// Family Controls / App Groups entitlements are added). In that fallback
    /// state cross-process sharing with the extensions won't work, but the app
    /// itself runs fine for on-device testing of onboarding and the reader. Once
    /// the App Groups capability is added, the suite resolves and everything uses
    /// the group with no code change.
    public static var defaults: UserDefaults {
        guard let suite = UserDefaults(suiteName: identifier) else {
            #if DEBUG
            print("[bookrot] App Group '\(identifier)' not configured on this target — falling back to standard defaults (no cross-process sharing).")
            #endif
            return .standard
        }
        return suite
    }

    /// Shared on-disk container for the App Group, for any file-based shared state.
    public static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }
}
