import SwiftUI
import BookrotKit

/// Compact capsule showing earned (spendable) screen time in whole minutes.
/// Used in the reader toolbar, the Library, and anywhere the running balance
/// is worth surfacing.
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
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(OnboardingTheme.accent.opacity(0.15), in: Capsule())
        .foregroundStyle(OnboardingTheme.accent)
    }
}

#Preview {
    BalancePill(text: "15 min")
}
