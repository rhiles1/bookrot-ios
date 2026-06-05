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

// The real blocked-apps selection is a `FamilyActivitySelection` captured via
// `FamilyActivityPicker` (Settings) and stored in the App Group through
// `FamilySelectionStore` / `SharedStore.saveSelectionData` (M2). The earlier
// name-based mock store was removed when the real picker landed.
