import XCTest
@testable import BookrotKit

private final class InMemoryStore: LedgerStore {
    var state: LedgerState
    init(_ state: LedgerState = LedgerState()) { self.state = state }
    func load() -> LedgerState { state }
    func save(_ state: LedgerState) { self.state = state }
}

/// Covers the prepaid-block burn-down math: spending debits minutes up front and
/// records a wall-clock expiry; the block ends on `endBlock`/`expireIfElapsed`.
/// The Screen Time orchestration is device-only, but this is the accounting it
/// depends on.
final class GrantSessionTests: XCTestCase {

    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    private func controller(_ store: LedgerStore) -> LedgerController {
        LedgerController(store: store, settingsProvider: { EarnSettings(secondsPerUnit: 60) })
    }

    // MARK: spend

    func testSpendDebitsUpfrontAndSetsExpiry() {
        let store = InMemoryStore(LedgerState(balanceSeconds: 600)) // 10 min
        let result = controller(store).spend(minutes: 5, now: t0)
        XCTAssertEqual(result?.minutes, 5)
        XCTAssertEqual(store.state.balanceSeconds, 300, "5 min debited up front")
        XCTAssertEqual(store.state.grantExpiresAt, t0.addingTimeInterval(300))
        XCTAssertFalse(store.state.isShielded, "Spending unshields")
    }

    func testSpendClampsToBalance() {
        let store = InMemoryStore(LedgerState(balanceSeconds: 3 * 60 + 30)) // 3.5 min
        let result = controller(store).spend(minutes: 15, now: t0)
        XCTAssertEqual(result?.minutes, 3, "Clamped to whole affordable minutes")
        XCTAssertEqual(store.state.balanceSeconds, 30, "Only the 3 spent minutes are debited")
    }

    func testSpendNilWhenBelowOneMinute() {
        let store = InMemoryStore(LedgerState(balanceSeconds: 59, isShielded: true))
        XCTAssertNil(controller(store).spend(minutes: 5, now: t0))
        XCTAssertTrue(store.state.isShielded, "Sub-minute balance leaves the shield untouched")
        XCTAssertNil(store.state.grantExpiresAt)
    }

    func testSpendNilForNonPositiveRequest() {
        let store = InMemoryStore(LedgerState(balanceSeconds: 600))
        XCTAssertNil(controller(store).spend(minutes: 0, now: t0))
        XCTAssertEqual(store.state.balanceSeconds, 600)
    }

    // MARK: endBlock / expireIfElapsed

    func testEndBlockClearsExpiryAndReshields() {
        let store = InMemoryStore(
            LedgerState(balanceSeconds: 120, isShielded: false,
                        grantExpiresAt: t0.addingTimeInterval(300))
        )
        controller(store).endBlock()
        XCTAssertNil(store.state.grantExpiresAt)
        XCTAssertTrue(store.state.isShielded)
        XCTAssertEqual(store.state.balanceSeconds, 120, "Ending a block never touches the balance")
    }

    func testExpireIfElapsedReshieldsWhenDeadlinePassed() {
        let store = InMemoryStore(
            LedgerState(balanceSeconds: 0, isShielded: false,
                        grantExpiresAt: t0.addingTimeInterval(300))
        )
        let c = controller(store)
        XCTAssertFalse(c.expireIfElapsed(now: t0.addingTimeInterval(299)), "Still inside the block")
        XCTAssertFalse(store.state.isShielded)
        XCTAssertTrue(c.expireIfElapsed(now: t0.addingTimeInterval(300)), "Deadline reached")
        XCTAssertTrue(store.state.isShielded)
        XCTAssertNil(store.state.grantExpiresAt)
    }

    func testExpireIfElapsedNoopWithoutActiveBlock() {
        let store = InMemoryStore(LedgerState(balanceSeconds: 600, isShielded: true))
        XCTAssertFalse(controller(store).expireIfElapsed(now: t0))
    }

    func testMinutesRemainingRoundsUp() {
        let s = LedgerState(grantExpiresAt: t0.addingTimeInterval(150)) // 2.5 min
        XCTAssertEqual(s.minutesRemaining(now: t0), 3)
        XCTAssertNil(LedgerState().minutesRemaining(now: t0), "No block => nil")
        XCTAssertEqual(LedgerState(grantExpiresAt: t0).minutesRemaining(now: t0.addingTimeInterval(5)), 0,
                       "Past expiry clamps to 0")
    }

    // MARK: setShielded

    func testSetShielded() {
        let store = InMemoryStore(LedgerState(isShielded: false))
        controller(store).setShielded(true)
        XCTAssertTrue(store.state.isShielded)
    }
}
