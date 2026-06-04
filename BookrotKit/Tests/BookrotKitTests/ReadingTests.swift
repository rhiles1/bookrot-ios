import XCTest
@testable import BookrotKit

final class ReadingTests: XCTestCase {

    func testBookTotalUnits() {
        let book = Book(id: "b", title: "T", author: "A", chapters: [
            Chapter(id: "c1", title: "One", units: [
                ReadingUnit(id: "u1", text: "a"), ReadingUnit(id: "u2", text: "b")
            ]),
            Chapter(id: "c2", title: "Two", units: [ReadingUnit(id: "u3", text: "c")])
        ])
        XCTAssertEqual(book.totalUnits, 3)
    }

    func testBookCodableRoundTrip() throws {
        let book = Book(id: "b", title: "T", author: "A", chapters: [
            Chapter(id: "c1", title: "One", units: [ReadingUnit(id: "u1", label: "1", text: "hi")])
        ])
        let data = try JSONEncoder().encode(book)
        let decoded = try JSONDecoder().decode(Book.self, from: data)
        XCTAssertEqual(book, decoded)
    }

    func testReadingProgressTracksReadUnits() {
        var p = ReadingProgress()
        XCTAssertFalse(p.isRead("u1"))
        p.readUnitIDs.insert("u1")
        XCTAssertTrue(p.isRead("u1"))
    }

    func testReadingProgressPersistence() {
        let suite = UserDefaults(suiteName: "test.reading.\(UUID().uuidString)")!
        var p = ReadingProgress(lastChapterIndex: 2, readUnitIDs: ["u1", "u2"])
        ReadingProgressStore.save(p, bookID: "book1", defaults: suite)
        let loaded = ReadingProgressStore.load(bookID: "book1", defaults: suite)
        XCTAssertEqual(loaded, p)
        // Distinct book has independent (empty) progress.
        XCTAssertEqual(ReadingProgressStore.load(bookID: "book2", defaults: suite), ReadingProgress())
        p.readUnitIDs.insert("u3")
        XCTAssertNotEqual(loaded, p)
    }

    func testFastTapGuardAllowsNormalPace() {
        var guard0 = FastTapGuard(maxTaps: 4, window: 3)
        let t0 = Date()
        // 3 taps spaced 1s apart -> all allowed.
        XCTAssertTrue(guard0.registerTap(at: t0))
        XCTAssertTrue(guard0.registerTap(at: t0.addingTimeInterval(1)))
        XCTAssertTrue(guard0.registerTap(at: t0.addingTimeInterval(2)))
    }

    func testFastTapGuardTripsOnBurst() {
        var guard0 = FastTapGuard(maxTaps: 4, window: 3)
        let t0 = Date()
        for i in 0..<4 { XCTAssertTrue(guard0.registerTap(at: t0.addingTimeInterval(Double(i) * 0.1))) }
        // 5th tap within the window exceeds maxTaps.
        XCTAssertFalse(guard0.registerTap(at: t0.addingTimeInterval(0.5)))
    }

    func testFastTapGuardWindowSlides() {
        var guard0 = FastTapGuard(maxTaps: 2, window: 3)
        let t0 = Date()
        XCTAssertTrue(guard0.registerTap(at: t0))
        XCTAssertTrue(guard0.registerTap(at: t0.addingTimeInterval(0.1)))
        XCTAssertFalse(guard0.registerTap(at: t0.addingTimeInterval(0.2)))
        // After the window passes, old taps drop out and tapping is allowed again.
        XCTAssertTrue(guard0.registerTap(at: t0.addingTimeInterval(4)))
    }
}
