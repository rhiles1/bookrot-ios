import Foundation

/// All onboarding "projection" arithmetic lives here in one place so the
/// dramatic screens (screen-time-over-a-lifetime, finish-a-book-in-X) stay
/// consistent and testable. Pure functions, no UI.
public enum Projection {

    // MARK: Lifetime assumptions
    public static let lifeExpectancyYears = 85.0
    public static let wakingHoursPerDay = 16.0
    public static let daysPerYear = 365.25

    /// Result of projecting a daily phone habit across a lifetime.
    public struct Lifetime: Equatable {
        /// Full 24-hour days per year spent on the phone.
        public let daysPerYear: Double
        /// Years of *waking* life consumed if the habit holds for a full life.
        public let wakingYearsOverLife: Double
    }

    public static func lifetime(hoursPerDay: Double) -> Lifetime {
        let h = max(0, hoursPerDay)
        let days = h * daysPerYear / 24.0
        let wakingYears = h * lifeExpectancyYears / wakingHoursPerDay
        return Lifetime(daysPerYear: days, wakingYearsOverLife: wakingYears)
    }

    // MARK: Reading assumptions (placeholders until M4 computes the real baseline)
    /// Average length of a bundled title (words); replaced by real per-book data in M4.
    public static let averageBookWords = 90_000.0
    /// Words per reading unit — the BSB average verse length, computed by the
    /// M4 content pipeline (`bookrot-ingest`) and emitted into `BookrotContent`.
    public static let baselineUnitWordCount = Double(BookrotContent.bsbBaselineUnitWordCount)

    // The "good news" projection models bookrot's ACTUAL mechanic: the user reads
    // units to EARN screen time (1 unit = `secondsPerUnit`, default 60s). It does
    // NOT assume they spend all their phone hours reading. So the relevant reading
    // volume is however many units it takes to earn back their current habit.

    /// Units the user reads per day to earn back `hoursPerDay` of screen time.
    /// With the default 60s/unit, earning 1 minute of screen time = reading 1 unit.
    public static func unitsToEarnDailyScreenTime(hoursPerDay: Double, secondsPerUnit: Int = 60) -> Double {
        let earnedSeconds = max(0, hoursPerDay) * 3600.0
        return earnedSeconds / Double(max(1, secondsPerUnit))
    }

    /// Words actually read per day to earn back the daily screen-time habit.
    public static func wordsReadPerDay(hoursPerDay: Double,
                                       secondsPerUnit: Int = 60,
                                       unitWords: Double = baselineUnitWordCount) -> Double {
        unitsToEarnDailyScreenTime(hoursPerDay: hoursPerDay, secondsPerUnit: secondsPerUnit) * unitWords
    }

    /// Days to finish one book at that earned-reading pace.
    public static func daysToFinishBook(hoursPerDay: Double,
                                        secondsPerUnit: Int = 60,
                                        bookWords: Double = averageBookWords,
                                        unitWords: Double = baselineUnitWordCount) -> Double {
        let wpd = wordsReadPerDay(hoursPerDay: hoursPerDay, secondsPerUnit: secondsPerUnit, unitWords: unitWords)
        guard wpd > 0 else { return .infinity }
        return bookWords / wpd
    }

    /// Books per year at that earned-reading pace.
    public static func booksPerYear(hoursPerDay: Double,
                                    secondsPerUnit: Int = 60,
                                    bookWords: Double = averageBookWords,
                                    unitWords: Double = baselineUnitWordCount) -> Double {
        let wpd = wordsReadPerDay(hoursPerDay: hoursPerDay, secondsPerUnit: secondsPerUnit, unitWords: unitWords)
        guard bookWords > 0 else { return 0 }
        return wpd * daysPerYear / bookWords
    }
}
