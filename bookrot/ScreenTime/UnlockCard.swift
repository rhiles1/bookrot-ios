import SwiftUI
import Combine
import BookrotKit

/// Home-screen control for the prepaid-block spend model. Banking minutes never
/// auto-unlocks the apps — the user explicitly spends a block here (or via the
/// one-tap button on the block screen). Reflects four states: not set up, a live
/// unlock block, minutes available to spend, and nothing banked yet.
struct UnlockCard: View {
    let openRead: () -> Void
    let openSettings: () -> Void

    @State private var balanceMinutes = 0
    @State private var minutesRemaining: Int?
    @State private var isReady = false
    @State private var showSheet = false

    @ObservationIgnored private let ledger = LedgerController()
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground)))
        .onAppear(perform: reload)
        .onReceive(ticker) { _ in reload() }
        .sheet(isPresented: $showSheet) {
            SpendSheet(maxMinutes: balanceMinutes) { spend($0) }
        }
    }

    @ViewBuilder
    private var content: some View {
        if !isReady {
            stateRow(icon: "lock.slash", tint: .secondary,
                     title: "App blocking is off",
                     subtitle: "Choose the apps to block in Settings to start earning screen time.")
            actionButton("Open Settings", style: .secondary, action: openSettings)
        } else if let rem = minutesRemaining {
            stateRow(icon: "lock.open.fill", tint: .green,
                     title: "Apps unlocked",
                     subtitle: rem > 0 ? "About \(rem) min left, then they lock again." : "Wrapping up this session…")
            actionButton("Lock now", style: .secondary, action: lockNow)
        } else if balanceMinutes >= Self.minBlock {
            stateRow(icon: "lock.fill", tint: OnboardingTheme.accent,
                     title: "Apps are locked",
                     subtitle: "\(balanceMinutes) min banked — spend some to unlock your apps.")
            actionButton("Unlock apps", style: .primary) { showSheet = true }
        } else {
            let needed = Self.minBlock - balanceMinutes
            stateRow(icon: "lock.fill", tint: .secondary,
                     title: "Apps are locked",
                     subtitle: balanceMinutes == 0
                        ? "Read to bank at least \(Self.minBlock) min, then unlock your apps."
                        : "\(balanceMinutes) min banked — read \(needed) more to reach the \(Self.minBlock)-min minimum.")
            actionButton("Read to earn", style: .secondary, action: openRead)
        }
    }

    /// Minimum unlock block (mirrors `ScreenTimeController.minBlockMinutes`).
    private static let minBlock = ScreenTimeController.minBlockMinutes

    private func stateRow(icon: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(Circle().fill(tint.opacity(0.14)))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private enum ButtonStyleKind { case primary, secondary }

    private func actionButton(_ title: String, style: ButtonStyleKind, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(style == .primary ? .white : OnboardingTheme.accent)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(style == .primary ? AnyShapeStyle(OnboardingTheme.brandGradient)
                                                : AnyShapeStyle(OnboardingTheme.accent.opacity(0.12)))
                )
        }
        .buttonStyle(.plain)
    }

    private func reload() {
        ScreenTimeController.reconcile() // self-heal: apply midnight reset / expire blocks
        let s = ledger.state
        balanceMinutes = s.spendableMinutes
        if let expiry = s.grantExpiresAt, expiry > Date() {
            minutesRemaining = s.minutesRemaining()
        } else {
            minutesRemaining = nil
        }
        isReady = ScreenTimeController.isAuthorized && FamilySelectionStore.hasSelection
    }

    private func spend(_ minutes: Int) {
        _ = ScreenTimeController.spend(minutes: minutes)
        reload()
    }

    private func lockNow() {
        ScreenTimeController.shieldNow()
        reload()
    }
}

/// Sheet to pick how many minutes to spend. Options are capped to the balance,
/// plus an "all remaining" row when the balance isn't already a listed option.
private struct SpendSheet: View {
    let maxMinutes: Int
    let onSpend: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    private static let minBlock = ScreenTimeController.minBlockMinutes
    private static let options = [15, 30, 60, 120]

    private var listed: [Int] { Self.options.filter { $0 <= maxMinutes } }
    private var showAll: Bool { maxMinutes >= Self.minBlock && !Self.options.contains(maxMinutes) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(listed, id: \.self) { m in
                        optionRow(minutes: m, label: label(for: m))
                    }
                    if showAll {
                        optionRow(minutes: maxMinutes, label: "All \(label(for: maxMinutes))")
                    }
                } footer: {
                    Text("Minutes are spent up front and run on a timer. When the block ends, your apps lock again. Minimum block is \(Self.minBlock) minutes.")
                }
            }
            .navigationTitle("Unlock for…")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func optionRow(minutes: Int, label: String) -> some View {
        Button {
            onSpend(minutes)
            dismiss()
        } label: {
            HStack {
                Text(label).font(.body.weight(.medium))
                Spacer()
                Image(systemName: "lock.open.fill")
                    .font(.footnote)
                    .foregroundStyle(OnboardingTheme.accent)
            }
        }
    }

    private func label(for minutes: Int) -> String {
        minutes == 60 ? "1 hour"
            : minutes % 60 == 0 ? "\(minutes / 60) hours"
            : "\(minutes) min"
    }
}
