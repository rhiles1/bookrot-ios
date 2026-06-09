//
//  bookrotApp.swift
//  bookrot
//
//  Created by user on 6/3/26.
//

import SwiftUI
import BookrotKit

@main
struct bookrotApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .onChange(of: scenePhase) { _, phase in
            // Keep the shield in sync with the ledger: apply the midnight reset,
            // expire a finished unlock block (re-shield), and otherwise leave the
            // apps shielded. Never auto-unlocks — the user spends a block to
            // unlock. No-ops until Screen Time is authorized and apps are chosen.
            switch phase {
            case .active, .background:
                ScreenTimeController.reconcile()
            default:
                break
            }
        }
    }
}
