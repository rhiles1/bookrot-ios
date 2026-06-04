import Foundation
import UserNotifications
import BookrotKit

/// Wraps the OS permission requests used near the end of onboarding.
///
/// - Notifications: real `UNUserNotificationCenter` request (works now).
/// - Screen Time: real `FamilyControls` authorization, but only attempted when
///   `AppConfig.screenTimeAvailable` is true (needs the Family Controls
///   entitlement + a real device). Until then it's a no-op so the Simulator
///   flow never dead-ends.
enum PermissionsManager {

    @discardableResult
    static func requestNotifications() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    /// Returns true if Screen Time authorization is granted (or not applicable
    /// yet). The real call is wired here behind the feature flag so flipping
    /// `AppConfig.screenTimeAvailable` turns it on with no UI changes.
    @discardableResult
    static func requestScreenTimeIfAvailable() async -> Bool {
        guard BookrotKit.AppConfig.screenTimeAvailable else { return true }
        return await ScreenTimeAuthorization.request()
    }
}
