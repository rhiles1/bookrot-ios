import SwiftUI
import BookrotKit

// MARK: - Count-up number (animates from 0 to value on appear)

struct CountUpText: View {
    let value: Double
    var decimals: Int = 0
    var prefix: String = ""
    var suffix: String = ""
    @State private var current: Double = 0

    var body: some View {
        Text("\(prefix)\(format(current))\(suffix)")
            .contentTransition(.numericText(value: current))
            .onAppear {
                current = 0
                withAnimation(.easeOut(duration: 0.9)) { current = value }
            }
    }

    private func format(_ v: Double) -> String {
        String(format: "%.\(decimals)f", v)
    }
}

// MARK: - Welcome

struct WelcomeScreen: View {
    @State private var float = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                Circle().fill(OnboardingTheme.accent.opacity(0.12)).frame(width: 150, height: 150)
                Image(systemName: "book.fill")
                    .font(.system(size: 70, weight: .semibold))
                    .foregroundStyle(OnboardingTheme.brandGradient)
                    .offset(y: float ? -6 : 6)
            }
            .appear()
            .onAppear {
                withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { float = true }
            }
            Text("bookrot")
                .font(.system(size: 44, design: .serif).weight(.bold))
                .appear(delay: 0.1)
            Text("Earn your screen time by reading.\nYour distracting apps stay locked until you read to unlock them.")
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .appear(delay: 0.18)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding()
    }
}

// MARK: - Name

struct NameScreen: View {
    @Binding var name: String
    @FocusState private var focused: Bool

    var body: some View {
        OnboardingScaffold(title: "What should we call you?",
                           subtitle: "We'll use this to personalize your journey.") {
            TextField("Your name", text: $name)
                .textFieldStyle(.plain)
                .font(.title2)
                .padding()
                .background(RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
                    .fill(Color(.secondarySystemBackground)))
                .textContentType(.givenName)
                .submitLabel(.done)
                .focused($focused)
                .onAppear { focused = true }
        }
    }
}

// MARK: - Multi-select

struct MultiSelectScreen: View {
    let title: String
    let subtitle: String?
    let options: [String]
    let isSelected: (String) -> Bool
    let toggle: (String) -> Void

    var body: some View {
        OnboardingScaffold(title: title, subtitle: subtitle) {
            VStack(spacing: 12) {
                ForEach(options, id: \.self) { option in
                    OptionCard(label: option, selected: isSelected(option)) { toggle(option) }
                }
            }
        }
    }
}

// MARK: - Single-select

struct SingleSelectScreen: View {
    let title: String
    let subtitle: String?
    let options: [String]
    @Binding var selection: String?

    var body: some View {
        OnboardingScaffold(title: title, subtitle: subtitle) {
            VStack(spacing: 12) {
                ForEach(options, id: \.self) { option in
                    OptionCard(label: option, selected: selection == option) {
                        selection = option
                    }
                }
            }
        }
    }
}

// MARK: - Slider

struct SliderScreen: View {
    let title: String
    let subtitle: String?
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let unit: String

    var body: some View {
        OnboardingScaffold(title: title, subtitle: subtitle) {
            VStack(spacing: 28) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(value.clean)
                        .font(OnboardingTheme.bigStat)
                        .foregroundStyle(OnboardingTheme.brandGradient)
                        .contentTransition(.numericText(value: value))
                    Text(unit).font(.title2.weight(.semibold)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                Slider(value: $value, in: range, step: step)
                    .tint(OnboardingTheme.accent)
                    // Tick as the value changes while dragging (real device only).
                    .sensoryFeedback(.selection, trigger: value)
            }
            .padding(.top, 28)
            .animation(OnboardingTheme.smooth, value: value)
        }
    }
}

// MARK: - Info screens (what bookrot is / how it works)

private struct InfoRow: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(OnboardingTheme.accent.opacity(0.12))
                    .frame(width: 46, height: 46)
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(OnboardingTheme.brandGradient)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

struct WhatIsBookrotScreen: View {
    var body: some View {
        OnboardingScaffold(title: "What is bookrot?",
                           subtitle: "Reading, but make it rewarding.") {
            VStack(spacing: 20) {
                InfoRow(icon: "lock.fill",
                        title: "Your apps stay locked",
                        text: "Choose the apps that pull you in. bookrot keeps them shut.")
                    .appear(delay: 0.05)
                InfoRow(icon: "book.fill",
                        title: "Read to earn time",
                        text: "Open a classic book and read. Every passage banks screen-time minutes.")
                    .appear(delay: 0.12)
                InfoRow(icon: "lock.open.fill",
                        title: "Unlock and scroll",
                        text: "Spend the minutes you earned. Run out, and it's back to the page.")
                    .appear(delay: 0.19)
            }
            .padding(.top, 8)
        }
    }
}

struct HowItWorksScreen: View {
    var body: some View {
        OnboardingScaffold(title: "Here's the trick.",
                           subtitle: "A few pages buy a lot of screen time.") {
            VStack(spacing: 20) {
                InfoRow(icon: "text.book.closed.fill",
                        title: "Read a passage",
                        text: "Short, tappable sections — read at your own pace.")
                    .appear(delay: 0.05)
                InfoRow(icon: "plus.circle.fill",
                        title: "Bank the minutes",
                        text: "Reading is quick, but earns real screen time back.")
                    .appear(delay: 0.12)
                InfoRow(icon: "lock.open.fill",
                        title: "Your apps open up",
                        text: "Use what you earned — then read again to keep going.")
                    .appear(delay: 0.19)
            }
            .padding(.top, 8)
        }
    }
}

// MARK: - Screen-time projection

struct ProjectionScreen: View {
    let hoursPerDay: Double
    private var p: Projection.Lifetime { Projection.lifetime(hoursPerDay: hoursPerDay) }

    var body: some View {
        OnboardingScaffold(title: "Here's the hard truth.",
                           subtitle: "At \(hoursPerDay.clean) hours a day on your phone…") {
            VStack(alignment: .leading, spacing: 28) {
                statBlock(value: p.daysPerYear.rounded(), decimals: 0,
                          unit: "full days every year", note: "spent staring at a screen")
                statBlock(value: p.wakingYearsOverLife, decimals: 1,
                          unit: "years of your waking life", note: "gone, if this holds for a lifetime")
            }
            .padding(.top, 8)
        }
    }

    private func statBlock(value: Double, decimals: Int, unit: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            CountUpText(value: value, decimals: decimals)
                .font(OnboardingTheme.bigStat)
                .foregroundStyle(OnboardingTheme.brandGradient)
            Text(unit).font(.title3).bold()
            Text(note).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Book "good news"

struct BookGoodNewsScreen: View {
    let hoursPerDay: Double
    private var days: Double { Projection.daysToFinishBook(hoursPerDay: hoursPerDay) }
    private var perYear: Double { Projection.booksPerYear(hoursPerDay: hoursPerDay) }

    var body: some View {
        OnboardingScaffold(title: "Now the good news.",
                           subtitle: "Reading to earn back that screen time…") {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 2) {
                    CountUpText(value: days, decimals: days < 10 ? 1 : 0, prefix: "~", suffix: " days")
                        .font(OnboardingTheme.bigStat)
                        .foregroundStyle(OnboardingTheme.brandGradient)
                    Text("to finish a book at that pace").font(.title3).bold()
                }
                Text("That's about **\(Int(perYear.rounded())) books a year** — earned a few pages at a time.")
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 8)
        }
    }
}

// MARK: - Social proof (redesigned: rating header + testimonial cards)

struct SocialProofScreen: View {
    private struct Testimonial: Identifiable {
        let id = UUID(); let quote: String; let name: String
    }
    private let testimonials = [
        Testimonial(quote: "I finally read again instead of refreshing my feed.", name: "Maya R."),
        Testimonial(quote: "Locking Instagram behind a few pages actually works.", name: "Devin K."),
        Testimonial(quote: "I've read 9 books this year. Nine!", name: "Priya S.")
    ]

    var body: some View {
        OnboardingScaffold(title: "You're in good company.",
                           subtitle: "Thousands are trading doomscrolling for real reading.") {
            VStack(spacing: 16) {
                HStack(spacing: 10) {
                    Text("4.9").font(.system(size: 44, weight: .heavy, design: .rounded))
                        .foregroundStyle(OnboardingTheme.brandGradient)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 2) {
                            ForEach(0..<5, id: \.self) { _ in
                                Image(systemName: "star.fill").foregroundStyle(.yellow).font(.footnote)
                            }
                        }
                        Text("from thousands of readers")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.bottom, 4)

                ForEach(Array(testimonials.enumerated()), id: \.element.id) { idx, t in
                    testimonialCard(t).appear(delay: 0.1 + Double(idx) * 0.07)
                }
            }
        }
    }

    private func testimonialCard(_ t: Testimonial) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { _ in
                    Image(systemName: "star.fill").foregroundStyle(.yellow).font(.caption2)
                }
            }
            Text("\u{201C}\(t.quote)\u{201D}")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Text("— \(t.name)").font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
            .fill(Color(.secondarySystemBackground)))
    }
}

// MARK: - Science / replace

struct ScienceScreen: View {
    var body: some View {
        OnboardingScaffold(title: "Quitting is hard.\nSo don't just quit.", subtitle: nil) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Research on habit change is clear: you can't just remove a habit — you have to **replace** it.")
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.title)
                        .foregroundStyle(OnboardingTheme.brandGradient)
                    Text("bookrot swaps the empty scroll for a few pages — and your apps unlock.")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
                    .fill(OnboardingTheme.accent.opacity(0.1)))
            }
            .padding(.top, 8)
        }
    }
}

// MARK: - Paywall (selectable tiers; mock until M7 StoreKit)

struct PaywallScreen: View {
    @Binding var selectedTier: SubscriptionTier

    var body: some View {
        OnboardingScaffold(title: "Unlock bookrot",
                           subtitle: "Start your 3-day free trial. Cancel anytime.") {
            VStack(spacing: 12) {
                ForEach(SubscriptionTier.allCases) { tier in
                    TierCard(tier: tier, selected: selectedTier == tier) {
                        withAnimation(OnboardingTheme.springy) { selectedTier = tier }
                    }
                }
                Text("No charge today. Cancel anytime before your trial ends.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
            }
            .padding(.top, 8)
        }
    }
}

private struct TierCard: View {
    let tier: SubscriptionTier
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? OnboardingTheme.accent : .secondary)
                    .imageScale(.large)
                VStack(alignment: .leading, spacing: 3) {
                    Text(tier.title).font(.headline)
                    Text(tier.priceText).font(.subheadline).foregroundStyle(.secondary)
                    if let sub = tier.subtitle {
                        Text(sub).font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                if let badge = tier.badge {
                    Text(badge)
                        .font(.caption2).bold()
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(OnboardingTheme.brandGradient, in: Capsule())
                        .foregroundStyle(.white)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
                    .fill(selected ? OnboardingTheme.accent.opacity(0.12) : Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OnboardingTheme.cornerRadius)
                    .strokeBorder(selected ? OnboardingTheme.accent : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .animation(OnboardingTheme.springy, value: selected)
    }
}

// MARK: - Number formatting helpers

extension Double {
    /// Drops a trailing ".0" for whole numbers.
    var clean: String {
        truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", self) : String(format: "%.1f", self)
    }
    var oneDecimal: String { String(format: "%.1f", self) }
}
