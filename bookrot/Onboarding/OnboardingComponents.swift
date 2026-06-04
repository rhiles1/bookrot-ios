import SwiftUI

/// Slim, rounded progress bar shown at the top of every onboarding step.
struct OnboardingProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(OnboardingTheme.brandGradient)
                    .frame(width: max(6, min(1, progress) * geo.size.width))
                    .animation(OnboardingTheme.springy, value: progress)
            }
        }
        .frame(height: 8)
    }
}

/// Full-width primary call-to-action with a press-scale animation.
struct PrimaryButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void
    @State private var pressed = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .foregroundStyle(.white)
                .background(
                    RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
                        .fill(OnboardingTheme.brandGradient)
                        .opacity(enabled ? 1 : 0.4)
                )
                .scaleEffect(pressed ? 0.97 : 1)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .animation(OnboardingTheme.smooth, value: enabled)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in if !pressed { withAnimation(.easeOut(duration: 0.12)) { pressed = true } } }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.18)) { pressed = false } }
        )
    }
}

/// A selectable option row used by single- and multi-select survey screens.
struct OptionCard: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(label)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? OnboardingTheme.accent : Color.secondary)
                    .imageScale(.large)
                    .scaleEffect(selected ? 1.12 : 1)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
                    .fill(selected ? OnboardingTheme.accent.opacity(0.12) : Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
                    .strokeBorder(selected ? OnboardingTheme.accent : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .animation(OnboardingTheme.springy, value: selected)
    }
}

/// Standard layout for a "survey"-type step: title/subtitle + content, with the
/// content vertically centered so short screens don't look empty. The container
/// supplies the progress bar, back button, and Continue CTA around this.
struct OnboardingScaffold<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OnboardingTheme.contentSpacing) {
                Text(title)
                    .font(OnboardingTheme.title)
                    .fixedSize(horizontal: false, vertical: true)
                    .appear()
                if let subtitle {
                    Text(subtitle)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .appear(delay: 0.05)
                }
                content
                    .padding(.top, 4)
                    .appear(delay: 0.1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// Layout for a centered "hero"-type step (welcome, permissions): an icon,
/// title, and body centered on screen.
struct OnboardingHero<Extra: View>: View {
    let systemImage: String
    let title: String
    let message: String
    var footnote: String? = nil
    @ViewBuilder var extra: Extra

    init(systemImage: String, title: String, message: String, footnote: String? = nil,
         @ViewBuilder extra: () -> Extra = { EmptyView() }) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.footnote = footnote
        self.extra = extra()
    }

    var body: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 0)
            ZStack {
                Circle()
                    .fill(OnboardingTheme.accent.opacity(0.12))
                    .frame(width: 132, height: 132)
                Image(systemName: systemImage)
                    .font(.system(size: 60, weight: .semibold))
                    .foregroundStyle(OnboardingTheme.brandGradient)
            }
            .appear()
            Text(title)
                .font(OnboardingTheme.title)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .appear(delay: 0.05)
            Text(message)
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .appear(delay: 0.1)
            extra
                .appear(delay: 0.15)
            if let footnote {
                Text(footnote)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                    .appear(delay: 0.2)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
    }
}
