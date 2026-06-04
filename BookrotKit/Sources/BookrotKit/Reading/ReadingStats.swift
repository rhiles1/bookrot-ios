import Foundation

/// Tracks how many reading units were credited per calendar day, for the home
/// dashboard's weekly chart and running totals. App-local (standard UserDefaults,
/// injectable for tests); not shared with the extensions.
public enum ReadingStatsStore {
    private static let key = "reading.dailyUnits.v1"

    private static func load(_ defaults: UserDefaults) -> [String: Int] {
        guard let data = defaults.data(forKey: key),
              let dict = try? JSONDecoder().decode([String: Int].self, from: data) else { return [:] }
        return dict
    }

    private static func store(_ dict: [String: Int], _ defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(dict) { defaults.set(data, forKey: key) }
    }

    /// Adds `units` to the running count for `date`'s calendar day.
    public static func record(units: Int,
                              on date: Date = Date(),
                              calendar: Calendar = .current,
                              defaults: UserDefaults = .standard) {
        guard units > 0 else { return }
        var dict = load(defaults)
        dict[LedgerController.dayKey(date, calendar: calendar), default: 0] += units
        store(dict, defaults)
    }

    /// Subtracts `units` from `date`'s day count, clamped at zero. Used to undo a
    /// read when the user un-selects a unit. No-op for non-positive units.
    public static func remove(units: Int,
                              on date: Date = Date(),
                              calendar: Calendar = .current,
                              defaults: UserDefaults = .standard) {
        guard units > 0 else { return }
        var dict = load(defaults)
        let key = LedgerController.dayKey(date, calendar: calendar)
        let updated = (dict[key] ?? 0) - units
        dict[key] = updated > 0 ? updated : nil
        store(dict, defaults)
    }

    public static func units(on date: Date,
                             calendar: Calendar = .current,
                             defaults: UserDefaults = .standard) -> Int {
        load(defaults)[LedgerController.dayKey(date, calendar: calendar)] ?? 0
    }

    public static func totalUnits(defaults: UserDefaults = .standard) -> Int {
        load(defaults).values.reduce(0, +)
    }

    /// Number of consecutive days, ending on the most recent reading day, on which
    /// at least one unit was read. Today counts if you've read today; otherwise the
    /// streak is measured up to yesterday (a grace day so it doesn't read "broken"
    /// before you've opened a book today). Returns 0 if nothing was read today or
    /// yesterday.
    public static func currentStreak(asOf now: Date = Date(),
                                     calendar: Calendar = .current,
                                     defaults: UserDefaults = .standard) -> Int {
        let dict = load(defaults)
        func didRead(_ day: Date) -> Bool {
            (dict[LedgerController.dayKey(day, calendar: calendar)] ?? 0) > 0
        }
        let today = calendar.startOfDay(for: now)
        var anchor = today
        if !didRead(today) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
                  didRead(yesterday) else { return 0 }
            anchor = yesterday
        }
        var count = 0
        var day = anchor
        while didRead(day) {
            count += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    public struct DayCount: Identifiable, Equatable, Sendable {
        public let date: Date
        public let units: Int
        public var id: Date { date }
        public init(date: Date, units: Int) { self.date = date; self.units = units }
    }

    /// Units read for each of the last `n` days, oldest first, ending on `end`'s day.
    public static func lastDays(_ n: Int,
                                endingOn end: Date = Date(),
                                calendar: Calendar = .current,
                                defaults: UserDefaults = .standard) -> [DayCount] {
        let dict = load(defaults)
        let startOfEnd = calendar.startOfDay(for: end)
        return (0..<max(0, n)).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: startOfEnd) ?? startOfEnd
            return DayCount(date: day, units: dict[LedgerController.dayKey(day, calendar: calendar)] ?? 0)
        }
    }
}
