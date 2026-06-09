//
//  DeviceActivityMonitorExtension.swift
//  bookrotMonitor
//
//  Created by user on 6/3/26.
//

import DeviceActivity
import BookrotKit

/// Thin monitor extension for the prepaid-block burn-down loop. It does no
/// networking and no heavy work — it only ends the active block (re-shields) when
/// the block's wall-clock interval ends or its usage threshold is reached.
class DeviceActivityMonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)

        // A block schedule starts its interval the moment monitoring begins, so
        // we must NOT shield here. Only fold in the midnight reset.
        LedgerController().applyMidnightResetIfNeeded()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)

        // Wall-clock end of a >= 15-min block (or the daily window): re-shield.
        ScreenTimeController.handleBlockEnd()
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)

        // Usage threshold for a sub-15-min block reached: re-shield.
        ScreenTimeController.handleBlockEnd()
    }
}
