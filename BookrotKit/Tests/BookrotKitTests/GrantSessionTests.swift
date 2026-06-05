import XCTest
@testable import BookrotKit

private final class InMemoryStore: LedgerStore {
    var state: LedgerState
    init(_ state: LedgerState = LedgerState()) { self.state = state }
    func load() -> LedgerState { state }
    func save(_ state: LedgerState) { self.state = state }
}

/// Covers the M2 burn-down math: pre-arming a grant session and applying the
/// per-minute `tick.k` events. The actual Screen Time orchestration is
/// device-only, but this is the accounting it depends on.
final class GrantSessionTests: XCTestCase {

    private func controller(_ store: LedgerStore) -> LedgerController {
        LedgerController(store: store, settingsProvider: { EarnSettings(secondsPerUnit: 60) })
    }

    // MARK: beginGrantSession

    func testBeginGrantSessionArmsFloorOfBalanceMinutes() {
        let store = InMemoryStore(LedgerState(balanceSeconds: 5 * 60 + 30)) // 5.5 min
        let plan = controller(store).beginGrantSession()
        XCTAssertEqual(plan?.thresholdsMinutes, [1, 2, 3, 4, 5])
        XCTAssertEqual(store.state.sessionStartBalanceSeconds, 330)
        XCTAssertFalse(store.state.isShielded, "Starting a session unshields")
    }

    func testBeginGrantSessionCapsAt19Events() {
        let store = InMemoryStore(LedgerState(balanceSeconds: 60 * 60)) // 60 min banked
        let plan = controller(store).beginGrantSession()
        XCTAssertEqual(plan?.thresholdsMinutes.count, 19)
        XCTAssertEqual(plan?.thresholdsMinutes.last, 19)
    }

    func testBeginGrantSessionNilWhenNotSpendable() {
        let store = InMemoryStore(LedgerState(balanceSeconds: 59, isShielded: true))
        XCTAssertNil(controller(store).beginGrantSession())
        XCTAssertTrue(store.state.isShielded, "Sub-minute balance leaves the shield untouched")
    }

    // MARK: applyTick

    func testTickRecomputesFromSessionStartNotBlindDecrement() {
        let store = InMemoryStore(
            LedgerState(balanceSeconds: 300, isShielded: false, sessionStartBalanceSeconds: 300)
        )
        let c = controller(store)
        // Tick 2 => 2 minutes used this session => 300 - 120 = 180s remaining.
        let r = c.applyTick(minute: 2)
        XCTAssertEqual(r.state.balanceSeconds, 180)
        XCTAssertFalse(r.shouldShield)
    }

    func testTickPartialUsageIsCreditedCorrectly() {
        // 5 min granted, user only uses 3 then stops: only ticks 1..3 fire.
        let store = InMemoryStore(
            LedgerState(balanceSeconds: 300, isShielded: false, sessionStartBalanceSeconds: 300)
        )
        let c = controller(store)
        _ = c.applyTick(minute: 1)
        _ = c.applyTick(minute: 2)
        let r = c.applyTick(minute: 3)
        XCTAssertEqual(r.state.balanceSeconds, 120, "3 of 5 min used => 2 min remain")
        XCTAssertFalse(r.shouldShield)
        XCTAssertEqual(store.state.sessionStartBalanceSeconds, 300, "Session continues")
    }

    func testTickReshieldsWhenBalanceDropsBelowOneMinute() {
        let store = InMemoryStore(
            LedgerState(balanceSeconds: 180, isShielded: false, sessionStartBalanceSeconds: 180)
        )
        let r = controller(store).applyTick(minute: 3) // exhausts the 3 min grant
        XCTAssertEqual(r.state.balanceSeconds, 0)
        XCTAssertTrue(r.shouldShield)
        XCTAssertTrue(store.state.isShielded)
        XCTAssertNil(store.state.sessionStartBalanceSeconds, "Session ends on exhaustion")
    }

    func testTickReshieldsAtCapEvenIfBalanceRemains() {
        // 30 min banked but capped at 19 events; tick 19 must re-shield so the
        // app re-arms a fresh session for the remainder.
        let store = InMemoryStore(
            LedgerState(balanceSeconds: 1800, isShielded: false, sessionStartBalanceSeconds: 1800)
        )
        let r = controller(store).applyTick(minute: 19)
        XCTAssertEqual(r.state.balanceSeconds, 1800 - 19 * 60) // 660s left
        XCTAssertTrue(r.shouldShield, "Hitting the 19-event cap re-shields to re-arm")
        XCTAssertNil(store.state.sessionStartBalanceSeconds)
    }

    func testTickNeverGoesNegative() {
        let store = InMemoryStore(
            LedgerState(balanceSeconds: 120, isShielded: false, sessionStartBalanceSeconds: 120)
        )
        let r = controller(store).applyTick(minute: 5) // more than granted
        XCTAssertEqual(r.state.balanceSeconds, 0)
        XCTAssertTrue(r.shouldShield)
    }

    // MARK: setShielded

    func testSetShielded() {
        let store = InMemoryStore(LedgerState(isShielded: false))
        controller(store).setShielded(true)
        XCTAssertTrue(store.state.isShielded)
    }
}
