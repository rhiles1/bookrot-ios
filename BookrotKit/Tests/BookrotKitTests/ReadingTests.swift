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

    func testReadingUnitParagraphFlagRoundTrips() throws {
        let start = ReadingUnit(id: "u1", text: "Opening line.", startsParagraph: true)
        let cont = ReadingUnit(id: "u2", text: "Same paragraph.")
        let encoder = JSONEncoder()
        let startJSON = String(data: try encoder.encode(start), encoding: .utf8)!
        let contJSON = String(data: try encoder.encode(cont), encoding: .utf8)!
        // Paragraph starts carry the compact "p" flag; mid-paragraph units omit it.
        XCTAssertTrue(startJSON.contains("\"p\":true"))
        XCTAssertFalse(contJSON.contains("\"p\""))
        // Round trip preserves the flag.
        let decoder = JSONDecoder()
        XCTAssertTrue(try decoder.decode(ReadingUnit.self, from: Data(startJSON.utf8)).startsParagraph)
        XCTAssertFalse(try decoder.decode(ReadingUnit.self, from: Data(contJSON.utf8)).startsParagraph)
    }

    func testReadingUnitDecodesLegacyJSONWithoutParagraphFlag() throws {
        // Data predating the flag decodes with startsParagraph == false.
        let legacy = Data(#"{"id":"u1","text":"Hello"}"#.utf8)
        let unit = try JSONDecoder().decode(ReadingUnit.self, from: legacy)
        XCTAssertFalse(unit.startsParagraph)
        XCTAssertEqual(unit.text, "Hello")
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

    func testScrollPaceGuardAllowsNormalPace() {
        // 300 wpm reader: ~25-word units exiting every 5 seconds. Never flagged.
        var guard0 = ScrollPaceGuard(maxWordsPerMinute: 1500, window: 10)
        let t0 = Date()
        for i in 0..<12 {
            XCTAssertTrue(guard0.registerRead(words: 25, at: t0.addingTimeInterval(Double(i) * 5)))
        }
    }

    func testScrollPaceGuardRejectsAboveCap() {
        // Budget within a 10s window at 1500 wpm is 250 words.
        var guard0 = ScrollPaceGuard(maxWordsPerMinute: 1500, window: 10)
        let t0 = Date()
        XCTAssertEqual(guard0.windowBudgetWords, 250)
        // A fast flick: ten 25-word units within one second exhausts the budget…
        for i in 0..<10 {
            XCTAssertTrue(guard0.registerRead(words: 25, at: t0.addingTimeInterval(Double(i) * 0.1)))
        }
        // …so the 11th is rejected (would exceed 1500 wpm over the window).
        XCTAssertFalse(guard0.registerRead(words: 25, at: t0.addingTimeInterval(1.1)))
    }

    func testScrollPaceGuardRecoversAfterSlowingDown() {
        var guard0 = ScrollPaceGuard(maxWordsPerMinute: 1500, window: 10)
        let t0 = Date()
        XCTAssertTrue(guard0.registerRead(words: 250, at: t0))
        XCTAssertFalse(guard0.registerRead(words: 25, at: t0.addingTimeInterval(1)))
        // Once the burst slides out of the window, crediting resumes.
        XCTAssertTrue(guard0.registerRead(words: 25, at: t0.addingTimeInterval(11)))
    }

    func testScrollPaceGuardRejectedReadsAreNotRecorded() {
        var guard0 = ScrollPaceGuard(maxWordsPerMinute: 1500, window: 10)
        let t0 = Date()
        XCTAssertTrue(guard0.registerRead(words: 240, at: t0))
        // Rejected (240 + 20 > 250) but not recorded…
        XCTAssertFalse(guard0.registerRead(words: 20, at: t0.addingTimeInterval(0.5)))
        // …so a smaller unit that fits the remaining budget still credits.
        XCTAssertTrue(guard0.registerRead(words: 10, at: t0.addingTimeInterval(1)))
    }

    func testScrollPaceGuardWordCount() {
        XCTAssertEqual(ScrollPaceGuard.wordCount(of: "one two  three\nfour"), 4)
        XCTAssertEqual(ScrollPaceGuard.wordCount(of: ""), 0)
    }
}
