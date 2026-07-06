//
//  ShieldConfigurationExtension.swift
//  bookrotShield
//
//  Created by user on 6/3/26.
//

import ManagedSettings
import ManagedSettingsUI
import UIKit
import BookrotKit

/// Customizes the block screen shown over a shielded app. Kept lightweight — the
/// shield extension runs in a memory-limited process. The background is fully
/// opaque (no blur), and the copy/primary button reflect the two-step nudge:
/// before the first press it invites the user to open bookrot; after the nudge
/// it tells them to tap the notification or press again to close.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {

    private var bookrotShield: ShieldConfiguration {
        let accent = UIColor(red: 0.35, green: 0.34, blue: 0.84, alpha: 1.0)
        // Completely opaque background (alpha 1.0) with no blur.
        let background = UIColor(red: 0.05, green: 0.05, blue: 0.09, alpha: 1.0)
        let icon = UIImage(systemName: "book.closed.fill")?
            .withTintColor(.white, renderingMode: .alwaysOriginal)

        // The primary button nudges the user into bookrot (it can't launch the app
        // directly): first press posts a reminder and keeps the shield up; a
        // second press closes to the Home Screen. Unlocking happens inside
        // bookrot, so the shield never spends minutes itself.
        let awaitingSecondPress = ShieldInteraction.awaitingSecondPress()
        let subtitleText = awaitingSecondPress
            ? "We sent you a reminder — tap it to open bookrot. Press again to close this app."
            : "Open bookrot and read to earn time for this app."
        let primaryText = awaitingSecondPress ? "Close app" : "Open bookrot"

        return ShieldConfiguration(
            backgroundBlurStyle: nil,
            backgroundColor: background,
            icon: icon,
            title: ShieldConfiguration.Label(
                text: "Locked until you read",
                color: .white
            ),
            subtitle: ShieldConfiguration.Label(
                text: subtitleText,
                color: UIColor(white: 1.0, alpha: 0.7)
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: primaryText,
                color: .white
            ),
            primaryButtonBackgroundColor: accent
        )
    }

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        bookrotShield
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        bookrotShield
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        bookrotShield
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        bookrotShield
    }
}
