import Foundation

/// Read/write access to all shared state in the App Group. The app and
/// extensions go through this; nothing reads the suite keys directly.
public enum SharedStore {
    private enum Keys {
        static let ledger = "ledgerState"
        static let earnSettings = "earnSettings"
        static let selection = "familyActivitySelection"
    }

    // MARK: Ledger

    public static func loadLedger() -> LedgerState {
        guard let data = AppGroup.defaults.data(forKey: Keys.ledger),
              let state = try? JSONDecoder().decode(LedgerState.self, from: data) else {
            return LedgerState()
        }
        return state
    }

    public static func saveLedger(_ state: LedgerState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        AppGroup.defaults.set(data, forKey: Keys.ledger)
    }

    // MARK: Earn settings

    public static func loadEarnSettings() -> EarnSettings {
        guard let data = AppGroup.defaults.data(forKey: Keys.earnSettings),
              let settings = try? JSONDecoder().decode(EarnSettings.self, from: data) else {
            return EarnSettings()
        }
        return settings
    }

    public static func saveEarnSettings(_ settings: EarnSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        AppGroup.defaults.set(data, forKey: Keys.earnSettings)
    }

    // MARK: Family activity selection
    //
    // Stored as an opaque encoded blob. The shared layer intentionally does NOT
    // import FamilyControls (iOS-only) so it stays host-buildable. The app and
    // extensions decode this Data back into a FamilyActivitySelection in M2.

    public static func loadSelectionData() -> Data? {
        AppGroup.defaults.data(forKey: Keys.selection)
    }

    public static func saveSelectionData(_ data: Data) {
        AppGroup.defaults.set(data, forKey: Keys.selection)
    }

    // MARK: Convenience

    public static var spendableMinutes: Int { loadLedger().spendableMinutes }
}
