import XCTest
@testable import BookrotKit

final class ReadingStatsTests: XCTestCase {

    private func makeDefaults() -> UserDefaults {
        let suite = "ReadingStatsTests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        d.removePersistentDomain(forName: suite)
        return d
    }

    func testRecordAccumulatesPerDay() {
        let d = makeDefaults()
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        ReadingStatsStore.record(units: 2, on: day, defaults: d)
        ReadingStatsStore.record(units: 3, on: day, defaults: d)
        XCTAssertEqual(ReadingStatsStore.units(on: day, defaults: d), 5)
    }

    func testNonPositiveIsIgnored() {
        let d = makeDefaults()
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        ReadingStatsStore.record(units: 0, on: day, defaults: d)
        ReadingStatsStore.record(units: -4, on: day, defaults: d)
        XCTAssertEqual(ReadingStatsStore.units(on: day, defaults: d), 0)
        XCTAssertEqual(ReadingStatsStore.totalUnits(defaults: d), 0)
    }

    func testLastDaysReturnsOrderedWindowEndingToday() {
        let d = makeDefaults()
        let cal = Calendar.current
        let today = Date(timeIntervalSince1970: 1_700_000_000)
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        ReadingStatsStore.record(units: 4, on: today, defaults: d)
        ReadingStatsStore.record(units: 1, on: yesterday, defaults: d)

        let week = ReadingStatsStore.lastDays(7, endingOn: today, defaults: d)
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(week.last?.units, 4)            // today is last
        XCTAssertEqual(week[week.count - 2].units, 1) // yesterday
        XCTAssertEqual(week.first?.units, 0)           // 6 days ago, no reads
        XCTAssertEqual(ReadingStatsStore.totalUnits(defaults: d), 5)
    }
}
