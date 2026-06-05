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
            // Keep the shield in sync with the ledger: arm a burn-down session
            // when leaving the app with time banked, and apply the midnight reset
            // / re-shield on return. No-ops until Screen Time is authorized and
            // apps are selected.
            switch phase {
            case .active, .background:
                ScreenTimeController.reconcile()
            default:
                break
            }
        }
    }
}
