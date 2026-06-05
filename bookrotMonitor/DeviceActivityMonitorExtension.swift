//
//  DeviceActivityMonitorExtension.swift
//  bookrotMonitor
//
//  Created by user on 6/3/26.
//

import DeviceActivity
import BookrotKit

/// Thin monitor extension for the burn-down loop (M2). It does no networking and
/// no heavy work — it only reacts to pre-armed minute thresholds and updates the
/// shared ledger / shield via `ScreenTimeController`.
class DeviceActivityMonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)

        // New day: apply the midnight reset, then ensure apps are shielded if
        // there's nothing spendable banked.
        let ledger = LedgerController()
        ledger.applyMidnightResetIfNeeded()
        if ledger.state.balanceSeconds < 60 {
            ScreenTimeController.shieldNow()
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)

        // End of the daily window: clear any in-flight session so the next day
        // starts clean.
        ScreenTimeController.shieldNow()
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)

        // "tick.k" => k minutes of monitored usage elapsed this session.
        // ScreenTimeController recomputes the balance from the session start and
        // re-shields when the grant is spent.
        ScreenTimeController.handleTick(event.rawValue)
    }
}
