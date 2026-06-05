import SwiftUI
import BookrotKit

/// Compact capsule showing earned (spendable) screen time in whole minutes.
/// Used in the reader, the Library, the Home screen, and anywhere the running
/// balance is worth surfacing. It is a single, self-contained pill — when it
/// lives in a navigation-bar toolbar on iOS 26 the system would otherwise wrap
/// it in a second "glass" capsule, so call `.hideSharedBackgroundIfAvailable()`
/// on that `ToolbarItem` to keep it a single pill.
struct BalancePill: View {
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "clock.fill").font(.caption2)
            Text(text)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(OnboardingTheme.accent.opacity(0.16), in: Capsule())
        .foregroundStyle(OnboardingTheme.accent)
    }
}

extension ToolbarContent {
    /// On iOS 26+ removes the automatic shared "glass" background the system
    /// draws behind a toolbar item (which would double up with a view that is
    /// already a pill). No-op on earlier OSes.
    @ToolbarContentBuilder
    func hideSharedBackgroundIfAvailable() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

#Preview {
    BalancePill(text: "15 min")
}
