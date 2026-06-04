import SwiftUI

/// Design tokens for the onboarding flow. When real reference screenshots land
/// in `reference/screenshots/`, refine these to match.
enum OnboardingTheme {
    static let accent = Color.accentColor
    static let cornerRadius: CGFloat = 18
    static let screenPadding: CGFloat = 24
    static let contentSpacing: CGFloat = 16

    static let title = Font.system(.largeTitle, design: .serif).weight(.bold)
    static let bigStat = Font.system(size: 60, weight: .heavy, design: .rounded)

    /// Subtle brand gradient used on hero/permission screens.
    static let brandGradient = LinearGradient(
        colors: [Color(red: 0.12, green: 0.42, blue: 1.0),
                 Color(red: 0.29, green: 0.20, blue: 0.80)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let springy = Animation.spring(response: 0.42, dampingFraction: 0.78)
    static let smooth = Animation.easeInOut(duration: 0.3)
}

// MARK: - Reusable animation modifiers

/// Fades + slides content up when it appears. Used to stagger entrance of
/// onboarding content for a more polished feel.
struct AppearModifier: ViewModifier {
    let delay: Double
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 16)
            .onAppear {
                withAnimation(OnboardingTheme.springy.delay(delay)) { shown = true }
            }
    }
}

extension View {
    func appear(delay: Double = 0) -> some View { modifier(AppearModifier(delay: delay)) }
}
