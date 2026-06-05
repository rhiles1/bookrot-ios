//
//  ContentView.swift
//  bookrot
//

import SwiftUI
import BookrotKit

/// M0 debug screen: proves the shared App Group plumbing works. The app writes a
/// token into the App Group; the monitor extension echoes it back (on device,
/// when a DeviceActivity interval starts). This whole screen is scaffolding that
/// will be replaced by the real reader/dashboard in later milestones.
struct ContentView: View {
    @State private var lastWrittenToken: String?
    @State private var lastEcho: String?
    @State private var roundTripConfirmed = false

    @State private var authorized = false
    @State private var selectedCount = 0
    @State private var balanceMinutes = 0
    @State private var isShielded = true

    var body: some View {
        Form {
            Section {
                LabeledContent("Authorized", value: authorized ? "Yes" : "No")
                if !authorized {
                    Button("Request Screen Time access") {
                        Task { _ = await ScreenTimeController.requestAuthorization(); refresh() }
                    }
                }
                LabeledContent("Apps selected", value: "\(selectedCount)")
                LabeledContent("Balance", value: LedgerState.minutesText(balanceMinutes))
                LabeledContent("Shielded", value: isShielded ? "Yes" : "No")
            } header: {
                Text("Screen Time (M2)")
            } footer: {
                Text("Shielding only works on a physical device. Pick apps in Settings, then use the buttons below to drive the burn-down loop.")
            }

            Section("M2 manual controls") {
                #if DEBUG
                Button("Credit 3 min") {
                    LedgerController().creditDebugMinutes(3); ScreenTimeController.reconcile(); refresh()
                }
                #endif
                Button("Start grant session (unshield + arm)") {
                    ScreenTimeController.startGrantSession(); refresh()
                }
                Button("Shield now") {
                    ScreenTimeController.shieldNow(); refresh()
                }
                Button("Reset balance to 0", role: .destructive) {
                    LedgerController().debit(units: 1_000_000); ScreenTimeController.shieldNow(); refresh()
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
        selectedCount = FamilySelectionStore.applicationTokens.count
        let state = LedgerController().state
        balanceMinutes = state.spendableMinutes
        isShielded = state.isShielded
    }
}

#Preview {
    ContentView()
}
