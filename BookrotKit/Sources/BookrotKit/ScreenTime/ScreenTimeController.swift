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

    /// Shields the chosen apps/categories now, ends any active block, and stops
    /// the monitoring session.
    public static func shieldNow() {
        applyShield()
        DeviceActivityCenter().stopMonitoring([grantActivity])
        LedgerController().endBlock()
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

    // MARK: Prepaid block (burn-down)

    /// The one-tap amount the block screen's primary button spends. 15 min is the
    /// floor at which a true wall-clock `DeviceActivitySchedule` can re-shield.
    public static let quickUnlockMinutes = 15

    /// Smallest wall-clock schedule iOS allows (minutes). Shorter blocks fall back
    /// to a single usage-threshold event.
    private static let minScheduleMinutes = 15

    /// Spends a prepaid block of up to `requested` minutes: debits the minutes up
    /// front, unshields, and arms exactly one re-shield trigger for that block:
    ///
    /// - `>= 15 min` → a one-shot `DeviceActivitySchedule` ending `m` minutes from
    ///   now (true wall-clock; re-shields on `intervalDidEnd`).
    /// - `< 15 min`  → a single usage-threshold event at `m` minutes (iOS won't
    ///   schedule a sub-15-min interval); re-shields on `eventDidReachThreshold`.
    ///
    /// Either way the ledger also records `grantExpiresAt`, so `reconcile()` is a
    /// wall-clock fail-safe if the system event is missed. No-ops when nothing is
    /// spendable or no apps are chosen.
    @discardableResult
    public static func spend(minutes requested: Int) -> Int {
        let ledger = LedgerController()
        let sel = selection
        let apps = sel.applicationTokens
        let cats = sel.categoryTokens
        let webs = sel.webDomainTokens
        guard !apps.isEmpty || !cats.isEmpty || !webs.isEmpty else { return 0 }

        let now = Date()
        guard let result = ledger.spend(minutes: requested, now: now) else { return 0 }
        let m = result.minutes

        let center = DeviceActivityCenter()
        center.stopMonitoring([grantActivity])
        do {
            if m >= minScheduleMinutes {
                let cal = Calendar.current
                let start = cal.dateComponents([.hour, .minute, .second], from: now)
                let end = cal.dateComponents([.hour, .minute, .second],
                                             from: now.addingTimeInterval(TimeInterval(m * 60)))
                let schedule = DeviceActivitySchedule(intervalStart: start, intervalEnd: end, repeats: false)
                try center.startMonitoring(grantActivity, during: schedule)
            } else {
                let schedule = DeviceActivitySchedule(
                    intervalStart: DateComponents(hour: 0, minute: 0),
                    intervalEnd: DateComponents(hour: 23, minute: 59, second: 59),
                    repeats: true
                )
                let event = DeviceActivityEvent(
                    applications: apps, categories: cats, webDomains: webs,
                    threshold: DateComponents(minute: m), includesPastActivity: false
                )
                try center.startMonitoring(grantActivity, during: schedule,
                                           events: [DeviceActivityEvent.Name(Identifiers.blockEventName): event])
            }
            clearShield()
            return m
        } catch {
            // Couldn't arm monitoring — refund the block and stay shielded.
            ledger.addMinutes(m)
            shieldNow()
            return 0
        }
    }

    /// Ends the current block: clears the expiry, re-shields, and stops the
    /// monitoring session. Called by the monitor extension on the block's end
    /// (schedule interval end or usage threshold) and by the fail-safe path.
    public static func handleBlockEnd() {
        LedgerController().endBlock()
        applyShield()
        DeviceActivityCenter().stopMonitoring([grantActivity])
    }

    // MARK: Reconcile

    /// Brings the shield/monitoring state in line with the ledger. Call on app
    /// launch, scene activation/background, after selection changes, etc.:
    /// - applies the midnight reset,
    /// - if a block is active and still in its window → keep apps open,
    /// - if a block has expired (missed end event) → re-shield,
    /// - otherwise → shield.
    ///
    /// Crucially this never auto-unlocks: banking minutes does not open the apps;
    /// the user must explicitly spend a block. No-ops until Screen Time is
    /// authorized and apps are chosen.
    public static func reconcile() {
        let ledger = LedgerController()
        ledger.applyMidnightResetIfNeeded()
        guard isAuthorized, FamilySelectionStore.hasSelection else { return }

        if ledger.state.grantExpiresAt != nil {
            if ledger.expireIfElapsed() {
                applyShield()
                DeviceActivityCenter().stopMonitoring([grantActivity])
            } else {
                clearShield() // block still active — keep apps usable
            }
        } else {
            shieldNow()
        }
    }
}
#endif
