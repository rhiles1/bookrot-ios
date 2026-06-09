import XCTest
@testable import BookrotKit

private final class InMemoryLedgerStore: LedgerStore {
    var state: LedgerState
    init(_ state: LedgerState = LedgerState()) { self.state = state }
    func load() -> LedgerState { state }
    func save(_ state: LedgerState) { self.state = state }
}

final class LedgerControllerTests: XCTestCase {

    /// Fixed gregorian/UTC calendar so day-key comparisons are deterministic.
    private var utcCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        var comps = DateComponents()
        comps.year = y; comps.month = m; comps.day = d; comps.hour = h
        return utcCalendar.date(from: comps)!
    }

    private func controller(_ store: LedgerStore,
                            secondsPerUnit: Int = 60,
                            now: @escaping () -> Date = Date.init) -> LedgerController {
        LedgerController(
            store: store,
            settingsProvider: { EarnSettings(secondsPerUnit: secondsPerUnit) },
            now: now,
            calendar: utcCalendar
        )
    }

    // MARK: credit

    func testCreditAddsSecondsPerUnit() {
        let store = InMemoryLedgerStore()
        let c = controller(store, secondsPerUnit: 60)
        c.credit(units: 3)
        XCTAssertEqual(store.state.balanceSeconds, 180)
    }

    func testCreditHonorsCustomRate() {
        let store = InMemoryLedgerStore()
        let c = controller(store, secondsPerUnit: 30)
        c.credit(units: 2)
        XCTAssertEqual(store.state.balanceSeconds, 60)
    }

    func testCreditAccumulates() {
        let store = InMemoryLedgerStore()
        let c = controller(store, secondsPerUnit: 60)
        c.credit(units: 1)
        c.credit(units: 2)
        XCTAssertEqual(store.state.balanceSeconds, 180)
    }

    func testCreditNonPositiveIsNoop() {
        let store = InMemoryLedgerStore(LedgerState(balanceSeconds: 120))
        let c = controller(store)
        c.credit(units: 0)
        c.credit(units: -5)
        XCTAssertEqual(store.state.balanceSeconds, 120)
    }

    // MARK: spendable (the "design for the minute" rule)

    func testSpendableFloors() {
        XCTAssertEqual(LedgerState(balanceSeconds: 59).spendableMinutes, 0)
        XCTAssertEqual(LedgerState(balanceSeconds: 60).spendableMinutes, 1)
        XCTAssertEqual(LedgerState(balanceSeconds: 125).spendableMinutes, 2)
    }

    func testNothingSpendableBelowOneMinute() {
        XCTAssertFalse(LedgerState(balanceSeconds: 59).isSpendable)
        XCTAssertTrue(LedgerState(balanceSeconds: 60).isSpendable)
    }

    // MARK: midnight reset

    func testMidnightResetZeroesWhenEnabledAndDayChanged() {
        let store = InMemoryLedgerStore(
            LedgerState(balanceSeconds: 300,
                        isShielded: false,
                        grantExpiresAt: Date(timeIntervalSince1970: 1_700_000_000),
                        resetAtMidnight: true,
                        lastResetDay: "2026-06-02")
        )
        let c = controller(store, now: { self.date(2026, 6, 3) })
        c.applyMidnightResetIfNeeded()
        XCTAssertEqual(store.state.balanceSeconds, 0)
        XCTAssertNil(store.state.grantExpiresAt)
        XCTAssertTrue(store.state.isShielded, "Reset re-shields")
        XCTAssertEqual(store.state.lastResetDay, "2026-06-03")
    }

    func testMidnightResetNoChangeSameDay() {
        let store = InMemoryLedgerStore(
            LedgerState(balanceSeconds: 300,
                        resetAtMidnight: true,
                        lastResetDay: "2026-06-03")
        )
        let c = controller(store, now: { self.date(2026, 6, 3) })
        c.applyMidnightResetIfNeeded()
        XCTAssertEqual(store.state.balanceSeconds, 300)
    }

    func testMidnightResetDisabledPreservesBalanceButTracksDay() {
        let store = InMemoryLedgerStore(
            LedgerState(balanceSeconds: 300,
                        resetAtMidnight: false,
                        lastResetDay: "2026-06-02")
        )
        let c = controller(store, now: { self.date(2026, 6, 3) })
        c.applyMidnightResetIfNeeded()
        XCTAssertEqual(store.state.balanceSeconds, 300, "Disabled reset must not zero the balance")
        XCTAssertEqual(store.state.lastResetDay, "2026-06-03", "Day should still be tracked")
    }

    func testEnablingResetMidDayDoesNotWipeImmediately() {
        // Reset was off across a day boundary (day tracked), then user enables it
        // the same day -> no wipe until the next day boundary.
        let store = InMemoryLedgerStore(
            LedgerState(balanceSeconds: 300,
                        resetAtMidnight: false,
                        lastResetDay: "2026-06-02")
        )
        controller(store, now: { self.date(2026, 6, 3) }).applyMidnightResetIfNeeded()
        store.state.resetAtMidnight = true
        controller(store, now: { self.date(2026, 6, 3, 23) }).applyMidnightResetIfNeeded()
        XCTAssertEqual(store.state.balanceSeconds, 300)
    }

    func testDayKeyFormatting() {
        XCTAssertEqual(LedgerController.dayKey(date(2026, 1, 9), calendar: utcCalendar), "2026-01-09")
    }
}
