#if os(iOS)
import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

/// The iOS-only Screen Time orchestration shared by the app and the monitor
/// extension. It glues the pure ledger math (`LedgerController`) to the three
/// system frameworks:
///
/// - `FamilyControls` — authorization + the opaque app selection.
/// - `ManagedSettings` — applying / clearing the shield.
/// - `DeviceActivity` — the pre-armed multi-threshold burn-down session.
///
/// Everything funnels through `LedgerController` (the single ledger mutator) so
/// accounting stays correct and unit-tested.
public enum ScreenTimeController {

    /// The default (shared) managed-settings store. The same unnamed store is
    /// visible to the app and all its extensions, so a shield applied here is
    /// the same one the monitor clears, and vice-versa.
    private static var managedStore: ManagedSettingsStore { ManagedSettingsStore() }

    private static var grantActivity: DeviceActivityName {
        DeviceActivityName(Identifiers.grantActivityName)
    }

    /// The full chosen selection (apps + categories + web domains). The picker
    /// frequently returns *category* selections (e.g. the user taps a whole
    /// group) rather than individual app tokens, so we must act on every token
    /// type — shielding only `applications` silently leaves category picks open.
    private static var selection: FamilyActivitySelection {
        FamilySelectionStore.load() ?? FamilyActivitySelection()
    }

    /// Applies the shield to every selected token type. Setting a slot to `nil`
    /// clears just that slot, so we explicitly nil empty ones.
    private static func applyShield() {
        let sel = selection
        let store = managedStore
        let cats = sel.categoryTokens
        store.shield.applications = sel.applicationTokens.isEmpty ? nil : sel.applicationTokens
        store.shield.applicationCategories = cats.isEmpty ? nil : .specific(cats)
        store.shield.webDomains = sel.webDomainTokens.isEmpty ? nil : sel.webDomainTokens
        store.shield.webDomainCategories = cats.isEmpty ? nil : .specific(cats)
    }

    // MARK: Authorization

    public static var isAuthorized: Bool {
        AuthorizationCenter.shared.authorizationStatus == .approved
    }

    @discardableResult
    public static func requestAuthorization() async -> Bool {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            return isAuthorized
        } catch {
            return false
        }
    }

    // MARK: Shield on/off

    /// Shields the chosen apps/categories now, records it, and stops any live
    /// grant session.
    public static func shieldNow() {
        applyShield()
        DeviceActivityCenter().stopMonitoring([grantActivity])
        LedgerController().setShielded(true)
    }

    /// Clears the shield across every token type (does not touch the ledger's
    /// session state).
    public static func clearShield() {
        let store = managedStore
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
        store.shield.webDomainCategories = nil
    }

    // MARK: Burn-down session

    /// Unshields the chosen apps and starts ONE monitoring activity with N
    /// pre-armed minute thresholds (1…N, N = min(floor(balance/60), 19)) on a
    /// daily schedule. Each event fires once as real usage crosses its
    /// threshold, which gives accurate per-minute accounting and correct partial
    /// usage. No-ops (and re-shields) when nothing is spendable.
    public static func startGrantSession() {
        let ledger = LedgerController()
        guard let plan = ledger.beginGrantSession() else {
            shieldNow()
            return
        }

        let sel = selection
        let apps = sel.applicationTokens
        let cats = sel.categoryTokens
        let webs = sel.webDomainTokens
        guard !apps.isEmpty || !cats.isEmpty || !webs.isEmpty else { return }

        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        for k in plan.thresholdsMinutes {
            events[DeviceActivityEvent.Name(Identifiers.tickEventName(k))] = DeviceActivityEvent(
                applications: apps,
                categories: cats,
                webDomains: webs,
                threshold: DateComponents(minute: k),
                includesPastActivity: false
            )
        }

        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59, second: 59),
            repeats: true
        )

        // Unshield only after the session is armed, so we never leave the apps
        // open without monitoring running.
        let center = DeviceActivityCenter()
        center.stopMonitoring([grantActivity])
        do {
            try center.startMonitoring(grantActivity, during: schedule, events: events)
            clearShield()
        } catch {
            // Couldn't arm monitoring — fail safe by re-shielding.
            shieldNow()
        }
    }

    /// Called by the monitor extension on each `tick.k` threshold. Recomputes the
    /// balance from the session start and re-shields when the grant is spent.
    public static func handleTick(_ eventRawValue: String) {
        guard let k = Identifiers.minute(fromTickEventName: eventRawValue) else { return }
        let result = LedgerController().applyTick(minute: k)
        if result.shouldShield {
            applyShield()
            DeviceActivityCenter().stopMonitoring([grantActivity])
        }
    }

    // MARK: Reconcile

    /// Brings the shield/monitoring state in line with the ledger. Call on app
    /// launch, scene activation/background, and after the balance changes:
    /// - applies the midnight reset,
    /// - if ≥ 1:00 is banked → (re)arm a burn-down session (apps usable),
    /// - otherwise → shield.
    ///
    /// No-ops until the user has authorized Screen Time and chosen apps.
    public static func reconcile() {
        let ledger = LedgerController()
        ledger.applyMidnightResetIfNeeded()
        guard isAuthorized, FamilySelectionStore.hasSelection else { return }
        if ledger.state.balanceSeconds >= 60 {
            startGrantSession()
        } else {
            shieldNow()
        }
    }
}
#endif
