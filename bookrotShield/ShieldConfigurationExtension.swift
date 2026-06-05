//
//  ShieldConfigurationExtension.swift
//  bookrotShield
//
//  Created by user on 6/3/26.
//

import ManagedSettings
import ManagedSettingsUI
import UIKit

/// Customizes the block screen shown over a shielded app. Kept lightweight — the
/// shield extension runs in a memory-limited process. Full visual polish is M8;
/// this is bookrot's baseline branded block screen.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {

    private var bookrotShield: ShieldConfiguration {
        let accent = UIColor(red: 0.35, green: 0.34, blue: 0.84, alpha: 1.0)
        return ShieldConfiguration(
            backgroundBlurStyle: .systemThinMaterialDark,
            backgroundColor: nil,
            icon: UIImage(systemName: "book.closed.fill"),
            title: ShieldConfiguration.Label(
                text: "Locked until you read",
                color: .label
            ),
            subtitle: ShieldConfiguration.Label(
                text: "Open bookrot and read to earn time for this app.",
                color: .secondaryLabel
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: "OK",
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
