import Foundation
import SwiftUI

/// User-selectable app theme. Persisted via `@AppStorage("settings.appearance")`
/// and applied at the root with `.preferredColorScheme`.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    /// `nil` means "follow the system setting".
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// App-local settings that aren't part of the shared ledger/earn state.
///
/// The blocked-apps list here is a MOCK: it stores plain app names so the
/// Settings UI is functional before Screen Time is wired up. The real selection
/// is a `FamilyActivitySelection` captured via `FamilyActivityPicker` and stored
/// in the App Group (`SharedStore.saveSelectionData`) in M2.
enum SettingsStore {
    private static let blockedAppsKey = "settings.blockedApps.mock"
    private static var defaults: UserDefaults { .standard }

    static func loadBlockedApps() -> Set<String> {
        Set(defaults.stringArray(forKey: blockedAppsKey) ?? [])
    }

    static func saveBlockedApps(_ apps: Set<String>) {
        defaults.set(Array(apps).sorted(), forKey: blockedAppsKey)
    }
}
