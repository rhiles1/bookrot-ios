import SwiftUI
import BookrotKit

// MARK: - Tier card

struct TierCard: View {
    let tier: SubscriptionTier
    let selected: Bool
    let action: () -> Void
    @Environment(SubscriptionStore.self) private var store

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? OnboardingTheme.accent : .secondary)
                    .imageScale(.large)
                VStack(alignment: .leading, spacing: 3) {
                    Text(tier.title).font(.headline)
                    Text(store.priceText(for: tier)).font(.subheadline).foregroundStyle(.secondary)
                    if let sub = subtitleText {
                        Text(sub)
                            .font(highlightsTrial ? .caption.weight(.semibold) : .caption)
                            .foregroundStyle(highlightsTrial ? AnyShapeStyle(OnboardingTheme.accent)
                                                             : AnyShapeStyle(.tertiary))
                    }
                }
                Spacer()
                if let badge = badgeText {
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

    /// Suppress the "7 DAYS FREE" badge once the user is no longer trial-eligible.
    private var badgeText: String? {
        if tier.hasFreeTrial, !store.showsFreeTrial(for: tier) { return nil }
        return tier.badge
    }

    /// The yearly card's trial line is the paywall's main hook: render it in the
    /// accent color while the user is trial-eligible.
    private var highlightsTrial: Bool {
        tier.hasFreeTrial && store.showsFreeTrial(for: tier)
    }

    /// Swap the trial subtitle for a neutral line once the trial no longer applies.
    private var subtitleText: String? {
        if tier.hasFreeTrial, !store.showsFreeTrial(for: tier) { return "Best value" }
        return tier.subtitle
    }
}

// MARK: - Shared paywall pieces

/// The selectable tier list + trial reassurance. Used by both the onboarding
/// paywall step and the root gate.
struct PaywallTierList: View {
    @Binding var selectedTier: SubscriptionTier
    @Environment(SubscriptionStore.self) private var store

    var body: some View {
        VStack(spacing: 12) {
            ForEach(SubscriptionTier.allCases) { tier in
                TierCard(tier: tier, selected: selectedTier == tier) {
                    withAnimation(OnboardingTheme.springy) { selectedTier = tier }
                }
            }
            Text(reassurance)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
        }
    }

    private var reassurance: String {
        store.showsFreeTrial(for: .yearly)
            ? "No charge today. Cancel anytime before your 7-day trial ends."
            : "Subscriptions auto-renew until cancelled. Cancel anytime in Settings."
    }
}

/// Restore button + Terms / Privacy links required on any subscription paywall.
struct PaywallLegalFooter: View {
    @Environment(SubscriptionStore.self) private var store

    var body: some View {
        VStack(spacing: 10) {
            Button("Restore Purchases") {
                Task { await store.restore() }
            }
            .font(.subheadline.weight(.medium))
            .disabled(store.isWorking)

            HStack(spacing: 4) {
                Link("Terms", destination: AppConfig.termsOfUseURL)
                Text("·").foregroundStyle(.tertiary)
                Link("Privacy Policy", destination: AppConfig.privacyPolicyURL)
            }
            .font(.caption)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Standalone gate

/// Full-screen hard paywall shown when onboarding is done but the user has no
/// active entitlement (e.g. trial expired, reinstall). Dismisses automatically
/// once `store.isEntitled` flips, because the root view re-routes.
struct PaywallView: View {
    @Environment(SubscriptionStore.self) private var store
    @State private var selectedTier: SubscriptionTier = .yearly

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: OnboardingTheme.contentSpacing) {
                    Text("Unlock bookrot")
                        .font(.largeTitle.bold())
                    Text("Earn screen time by reading. Subscribe to keep your apps locked until you've read.")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    PaywallTierList(selectedTier: $selectedTier)
                        .padding(.top, 4)
                }
                .padding(OnboardingTheme.screenPadding)
            }

            VStack(spacing: 14) {
                PrimaryButton(title: ctaTitle, enabled: !store.isWorking) {
                    Task { await store.purchase(tier: selectedTier) }
                }
                PaywallLegalFooter()
            }
            .padding(.horizontal, OnboardingTheme.screenPadding)
            .padding(.bottom, 12)
        }
    }

    private var ctaTitle: String {
        if store.isWorking { return "Please wait…" }
        return store.showsFreeTrial(for: selectedTier) ? "Start 7-day free trial" : "Subscribe"
    }
}
