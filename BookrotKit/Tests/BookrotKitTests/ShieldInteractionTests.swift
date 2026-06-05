import XCTest
@testable import BookrotKit

final class ShieldInteractionTests: XCTestCase {
    override func setUp() {
        super.setUp()
        ShieldInteraction.reset()
    }

    override func tearDown() {
        ShieldInteraction.reset()
        super.tearDown()
    }

    func testFirstPressNudges() {
        let t0 = Date()
        XCTAssertEqual(ShieldInteraction.registerPrimaryPress(now: t0), .nudge)
        XCTAssertTrue(ShieldInteraction.awaitingSecondPress(now: t0))
    }

    func testSecondPressWithinWindowCloses() {
        let t0 = Date()
        XCTAssertEqual(ShieldInteraction.registerPrimaryPress(now: t0), .nudge)
        let t1 = t0.addingTimeInterval(3)
        XCTAssertEqual(ShieldInteraction.registerPrimaryPress(now: t1), .close)
        // After a close the sequence resets.
        XCTAssertFalse(ShieldInteraction.awaitingSecondPress(now: t1))
    }

    func testPressAfterWindowStartsOver() {
        let t0 = Date()
        XCTAssertEqual(ShieldInteraction.registerPrimaryPress(now: t0), .nudge)
        // Past the window → a fresh visit nudges again rather than closing.
        let later = t0.addingTimeInterval(ShieldInteraction.windowSeconds + 1)
        XCTAssertFalse(ShieldInteraction.awaitingSecondPress(now: later))
        XCTAssertEqual(ShieldInteraction.registerPrimaryPress(now: later), .nudge)
    }

    func testThirdPressNudgesAgainAfterClose() {
        let t0 = Date()
        _ = ShieldInteraction.registerPrimaryPress(now: t0)               // nudge
        _ = ShieldInteraction.registerPrimaryPress(now: t0.addingTimeInterval(1)) // close (reset)
        // Next press is a brand-new first press.
        XCTAssertEqual(ShieldInteraction.registerPrimaryPress(now: t0.addingTimeInterval(2)), .nudge)
    }
}
