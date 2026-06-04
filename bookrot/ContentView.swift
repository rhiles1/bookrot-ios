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

    var body: some View {
        Form {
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
    }
}

#Preview {
    ContentView()
}
