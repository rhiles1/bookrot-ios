import XCTest
@testable import BookrotKit

final class BookrotKitTests: XCTestCase {

    func testLedgerSpendableFloorsToWholeMinutes() {
        XCTAssertEqual(LedgerState(balanceSeconds: 0).spendableMinutes, 0)
        XCTAssertEqual(LedgerState(balanceSeconds: 59).spendableMinutes, 0)
        XCTAssertEqual(LedgerState(balanceSeconds: 60).spendableMinutes, 1)
        XCTAssertEqual(LedgerState(balanceSeconds: 179).spendableMinutes, 2)
    }

    func testNothingSpendableBelowOneMinute() {
        XCTAssertFalse(LedgerState(balanceSeconds: 59).isSpendable)
        XCTAssertTrue(LedgerState(balanceSeconds: 60).isSpendable)
    }

    func testLedgerCodableRoundTrip() throws {
        let state = LedgerState(balanceSeconds: 125,
                                isShielded: false,
                                grantExpiresAt: Date(timeIntervalSince1970: 1_700_000_000),
                                resetAtMidnight: true,
                                lastResetDay: "2026-06-03")
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(LedgerState.self, from: data)
        XCTAssertEqual(state, decoded)
    }

    func testBlockEventNameIsStable() {
        XCTAssertEqual(Identifiers.blockEventName, "block")
        XCTAssertEqual(Identifiers.grantActivityName, "grant")
    }
}
