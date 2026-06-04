import XCTest
@testable import BookrotKit

final class ProjectionTests: XCTestCase {

    private let accuracy = 0.0001

    func testLifetimeWakingYears() {
        // 4 h/day over an 85-yr life at 16 waking h/day = 4 * 85 / 16 = 21.25 yrs.
        let p = Projection.lifetime(hoursPerDay: 4)
        XCTAssertEqual(p.wakingYearsOverLife, 21.25, accuracy: accuracy)
    }

    func testLifetimeDaysPerYear() {
        // 4 h/day = 4 * 365.25 / 24 = 60.875 full days/year.
        let p = Projection.lifetime(hoursPerDay: 4)
        XCTAssertEqual(p.daysPerYear, 60.875, accuracy: accuracy)
    }

    func testLifetimeZeroIsZero() {
        let p = Projection.lifetime(hoursPerDay: 0)
        XCTAssertEqual(p.daysPerYear, 0, accuracy: accuracy)
        XCTAssertEqual(p.wakingYearsOverLife, 0, accuracy: accuracy)
    }

    func testNegativeHoursClampToZero() {
        let p = Projection.lifetime(hoursPerDay: -5)
        XCTAssertEqual(p.wakingYearsOverLife, 0, accuracy: accuracy)
    }

    func testUnitsToEarnDailyScreenTime() {
        // At 60s/unit, earning 8h of screen time = 8*3600/60 = 480 units/day.
        XCTAssertEqual(Projection.unitsToEarnDailyScreenTime(hoursPerDay: 8), 480, accuracy: accuracy)
        // Halving the cost per unit doubles the reading required.
        XCTAssertEqual(Projection.unitsToEarnDailyScreenTime(hoursPerDay: 8, secondsPerUnit: 30), 960, accuracy: accuracy)
    }

    func testWordsReadPerDay() {
        // 480 units/day * baseline words/unit for an 8h habit.
        let expected = 480.0 * Projection.baselineUnitWordCount
        XCTAssertEqual(Projection.wordsReadPerDay(hoursPerDay: 8), expected, accuracy: accuracy)
    }

    func testDaysToFinishBookIsRealistic() {
        let wordsPerDay = 480.0 * Projection.baselineUnitWordCount
        XCTAssertEqual(Projection.daysToFinishBook(hoursPerDay: 8), 90_000.0 / wordsPerDay, accuracy: accuracy)
    }

    func testBooksPerYearIsRealistic() {
        // Believable books/year for an 8h habit — not the old ~464.
        let wordsPerDay = 480.0 * Projection.baselineUnitWordCount
        let books = Projection.booksPerYear(hoursPerDay: 8)
        XCTAssertEqual(books, wordsPerDay * 365.25 / 90_000.0, accuracy: accuracy)
        XCTAssertLessThan(books, 80)
    }

    func testDaysToFinishBookZeroHoursIsInfinite() {
        XCTAssertEqual(Projection.daysToFinishBook(hoursPerDay: 0), .infinity)
    }

    func testBooksPerYearScalesWithHours() {
        let one = Projection.booksPerYear(hoursPerDay: 1)
        let two = Projection.booksPerYear(hoursPerDay: 2)
        XCTAssertEqual(two, one * 2, accuracy: 0.001)
        XCTAssertGreaterThan(one, 0)
    }

    func testAnswersCodableRoundTrip() throws {
        let a = OnboardingAnswers(name: "Sam",
                                  goals: ["Read more books", "Better focus"],
                                  hoursOnPhonePerDay: 5,
                                  currentReadingMinutesPerDay: 20,
                                  distractingApps: ["TikTok", "YouTube"],
                                  reasonsHardToQuit: ["Endless feeds", "Boredom"],
                                  feelings: ["Drained", "Anxious"],
                                  tried: ["Pure willpower"])
        let data = try JSONEncoder().encode(a)
        let decoded = try JSONDecoder().decode(OnboardingAnswers.self, from: data)
        XCTAssertEqual(a, decoded)
    }
}
