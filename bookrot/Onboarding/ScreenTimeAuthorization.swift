import Foundation

#if canImport(FamilyControls)
import FamilyControls
#endif

/// The real Family Controls authorization call, isolated so it only runs when
/// the entitlement is present (gated by `AppConfig.screenTimeAvailable`). On the
/// Simulator / without the entitlement this fails gracefully and returns false.
enum ScreenTimeAuthorization {
    static func request() async -> Bool {
        #if canImport(FamilyControls)
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            return AuthorizationCenter.shared.authorizationStatus == .approved
        } catch {
            return false
        }
        #else
        return false
        #endif
    }
}
