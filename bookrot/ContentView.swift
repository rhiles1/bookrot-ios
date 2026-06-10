//
//  ContentView.swift
//  bookrot
//

import SwiftUI
import BookrotKit
import FamilyControls

/// M0 debug screen: proves the shared App Group plumbing works. The app writes a
/// token into the App Group; the monitor extension echoes it back (on device,
/// when a DeviceActivity interval starts). This whole screen is scaffolding that
/// will be replaced by the real reader/dashboard in later milestones.
struct ContentView: View {
    @State private var lastWrittenToken: String?
    @State private var lastEcho: String?
    @State private var roundTripConfirmed = false

    @State private var authorized = false
    @State private var appCount = 0
    @State private var categoryCount = 0
    @State private var webCount = 0
    @State private var balanceSeconds = 0
    @State private var isShielded = true
    @State private var blockText = "none"
    @State private var resetAtMidnight = false

    var body: some View {
        Form {
            Section {
                LabeledContent("Authorized", value: authorized ? "Yes" : "No")
                if !authorized {
                    Button("Request Screen Time access") {
                        Task { _ = await ScreenTimeController.requestAuthorization(); refresh() }
                    }
                }
                LabeledContent("Selected", value: "\(appCount) apps · \(categoryCount) cats · \(webCount) web")
                LabeledContent("Balance", value: "\(balanceSeconds)s (\(balanceSeconds / 60) min)")
                LabeledContent("Shielded", value: isShielded ? "Yes" : "No")
                LabeledContent("Active block", value: blockText)
                LabeledContent("Reset @ midnight", value: resetAtMidnight ? "ON" : "off")
            } header: {
                Text("Screen Time (M2)")
            } footer: {
                Text("Shielding only works on a physical device. Pick apps in Settings, then use the buttons below to drive the burn-down loop.")
            }

            Section("M2 manual controls") {
                Button("Spend 15-min block (unshield)") {
                    _ = ScreenTimeController.spend(minutes: ScreenTimeController.quickUnlockMinutes); refresh()
                }
                Button("Shield now") {
                    ScreenTimeController.shieldNow(); refresh()
                }
                Button("Reset balance to 0", role: .destructive) {
                    LedgerController().setBalanceSeconds(0); ScreenTimeController.shieldNow(); refresh()
                }
            }

            Section("App Group") {
                LabeledContent("Suite", value: AppGroup.identifier)
            }

            Section("Probe") {
                Button("Write test value from app") {
                    lastWrittenToken = AppGroupProbe.writeFromApp()
                    refresh()
                }
                LabeledContent("App wrote", value: lastWrittenToken ?? "—")
                LabeledContent("Extension echoed", value: lastEcho ?? "—")
                LabeledContent("Round-trip") {
                    Label(
                        roundTripConfirmed ? "Confirmed" : "Pending",
                        systemImage: roundTripConfirmed ? "checkmark.circle.fill" : "clock"
                    )
                    .foregroundStyle(roundTripConfirmed ? .green : .secondary)
                }
            }

            Section {
                Button("Refresh") { refresh() }
            } footer: {
                Text("The extension echo fires on device when a DeviceActivity interval starts (M2). On Simulator the round-trip stays Pending — App Group sharing is real, but the monitor extension only runs on a physical device.")
            }
        }
        .navigationTitle("App Group probe")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: refresh)
    }

    private func refresh() {
        lastWrittenToken = AppGroupProbe.lastAppWrite()
        lastEcho = AppGroupProbe.lastEcho()
        roundTripConfirmed = AppGroupProbe.roundTripConfirmed

        authorized = ScreenTimeController.isAuthorized
        let sel = FamilySelectionStore.load()
        appCount = sel?.applicationTokens.count ?? 0
        categoryCount = sel?.categoryTokens.count ?? 0
        webCount = sel?.webDomainTokens.count ?? 0
        let state = LedgerController().state
        balanceSeconds = state.balanceSeconds
        isShielded = state.isShielded
        resetAtMidnight = state.resetAtMidnight
        if let expiry = state.grantExpiresAt {
            let secs = Int(expiry.timeIntervalSinceNow)
            blockText = secs > 0 ? "ends in \(secs)s" : "expired \(-secs)s ago"
        } else {
            blockText = "none"
        }
    }
}

#Preview {
    ContentView()
}
