import SwiftUI
import RevenueCatUI
import BookrotKit

/// Shared by onboarding and the root access gate. RevenueCat renders localized
/// prices and eligible offers from the current offering's published paywall.
struct PaywallView: View {
    @Environment(SubscriptionStore.self) private var store

    var body: some View {
        Group {
            if let error = store.configurationError {
                ContentUnavailableView("Purchases unavailable", systemImage: "exclamationmark.triangle",
                                       description: Text(error))
            } else if let offering = store.offering {
                RevenueCatUI.PaywallView(offering: offering, displayCloseButton: false)
                    .onPurchaseCompleted { info in
                        store.accept(info)
                        if !store.isEntitled {
                            store.notice = "Your purchase completed, but bookrot Pro is not active yet. Please restore purchases or contact support."
                        }
                    }
                    .onRestoreCompleted { info in store.restored(info) }
                    .onPurchaseFailure { error in store.report(error) }
                    .onRestoreFailure { error in store.report(error) }
            } else if store.isLoadingOffering {
                ProgressView("Loading plans…")
            } else {
                ContentUnavailableView {
                    Label("Plans unavailable", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(store.offeringError ?? "Please load the available plans to continue.")
                } actions: {
                    Button("Try again") { Task { await store.loadOffering() } }
                    Button("Restore Purchases") { Task { await store.restore() } }
                        .disabled(store.isWorking)
                    Link("Contact support", destination: URL(string: "mailto:\(AppConfig.supportEmail)")!)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { if store.offering == nil { await store.loadOffering() } }
    }
}
