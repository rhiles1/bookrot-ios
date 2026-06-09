//
//  ShieldActionExtension.swift
//  bookrotShieldAction
//
//  Created by user on 6/3/26.
//

import ManagedSettings
import UserNotifications
import BookrotKit

/// Handles taps on bookrot's block screen. The shield can't launch bookrot
/// directly, so the primary button is a two-step nudge: the first press posts a
/// local notification (tapping it opens bookrot to read and earn time) and keeps
/// the shield up; a second press within the window returns the user to the Home
/// Screen. Kept thin — the only work is recording the press and scheduling one
/// notification.
class ShieldActionExtension: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, completionHandler: completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, completionHandler: completionHandler)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, completionHandler: completionHandler)
    }

    private func respond(to action: ShieldAction, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            // If minutes are banked, spend a quick block right here and let the
            // user back in (they reopen the now-unshielded app). Otherwise fall
            // back to the two-step nudge toward reading in bookrot.
            if ScreenTimeController.spend(minutes: ScreenTimeController.quickUnlockMinutes) > 0 {
                completionHandler(.close)
                return
            }
            switch ShieldInteraction.registerPrimaryPress() {
            case .nudge:
                postReminder()
                completionHandler(.defer) // keep the shield up, reload its copy
            case .close:
                completionHandler(.close) // boot the user back to the Home Screen
            }
        case .secondaryButtonPressed:
            completionHandler(.defer)
        default:
            completionHandler(.defer)
        }
    }

    /// Posts (or refreshes) a single "open bookrot" reminder. Tapping it launches
    /// bookrot. Reusing one identifier avoids stacking duplicates.
    private func postReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Time to read"
        content.body = "Open bookrot and read to earn screen time for your apps."
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "bookrot.shield.nudge",
            content: content,
            trigger: nil // deliver immediately
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
