#if os(iOS)
import Foundation
import FamilyControls
import ManagedSettings

/// Reads/writes the user's chosen apps (a `FamilyActivitySelection`) in the App
/// Group so the app and the monitor extension act on the same tokens.
///
/// Tokens are opaque: bookrot can shield/monitor them but can never read which
/// apps the user picked. The selection is stored as an encoded blob by
/// `SharedStore` (which itself stays FamilyControls-free / host-buildable).
public enum FamilySelectionStore {

    public static func load() -> FamilyActivitySelection? {
        guard let data = SharedStore.loadSelectionData() else { return nil }
        return try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
    }

    public static func save(_ selection: FamilyActivitySelection) {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        SharedStore.saveSelectionData(data)
    }

    /// The application tokens to shield/monitor (empty if nothing chosen).
    public static var applicationTokens: Set<ApplicationToken> {
        load()?.applicationTokens ?? []
    }

    /// The category tokens the user chose, if any.
    public static var categoryTokens: Set<ActivityCategoryToken> {
        load()?.categoryTokens ?? []
    }

    /// True when the user has chosen at least one app or category to lock.
    public static var hasSelection: Bool {
        guard let s = load() else { return false }
        return !s.applicationTokens.isEmpty || !s.categoryTokens.isEmpty || !s.webDomainTokens.isEmpty
    }
}
#endif
