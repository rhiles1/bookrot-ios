import SwiftUI
import BookrotKit

@MainActor
@Observable
final class HomeViewModel {
    var greeting: String = ""
    var name: String = ""
    var dateText: String = ""
    var passageText: String = ""
    var passageSource: String = ""
    var books: [BookProgress] = []
    var week: [ReadingStatsStore.DayCount] = []
    var streak: Int = 0
    var readToday: Bool = false
    var totalUnitsRead: Int = 0
    var libraryTotalUnits: Int = 0
    var balanceText: String = LedgerState.minutesText(0)

    struct BookProgress: Identifiable {
        let entry: LibraryEntry
        let readUnits: Int
        let lastReadAt: Date?
        var id: String { entry.id }
        var total: Int { entry.totalUnits }
        var fraction: Double { total > 0 ? min(1, Double(readUnits) / Double(total)) : 0 }
        var percent: Int { Int((fraction * 100).rounded()) }
    }

    init() { reload() }

    /// Fraction of the whole bundled library read so far (the journey ring).
    var journeyFraction: Double {
        libraryTotalUnits > 0 ? min(1, Double(totalUnitsRead) / Double(libraryTotalUnits)) : 0
    }
    var journeyPercent: Int { Int((journeyFraction * 100).rounded()) }

    func reload() {
        let answers = OnboardingStore.loadAnswers()
        let trimmed = answers.name.trimmingCharacters(in: .whitespacesAndNewlines)
        name = trimmed.isEmpty ? "reader" : trimmed

        let now = Date()
        greeting = Self.greeting(for: now)
        dateText = now.formatted(.dateTime.weekday(.wide).month(.wide).day()).uppercased()

        let library = LibraryLoader.entries()
        let all = library.map { entry -> BookProgress in
            let p = ReadingProgressStore.load(bookID: entry.id)
            return BookProgress(entry: entry, readUnits: p.readUnitIDs.count, lastReadAt: p.lastReadAt)
        }
        libraryTotalUnits = library.reduce(0) { $0 + $1.totalUnits }
        totalUnitsRead = all.reduce(0) { $0 + $1.readUnits }
        // Continue reading = only books actually started, most recently read first.
        books = all
            .filter { $0.readUnits > 0 }
            .sorted { ($0.lastReadAt ?? .distantPast) > ($1.lastReadAt ?? .distantPast) }

        week = ReadingStatsStore.lastDays(7, endingOn: now)
        streak = ReadingStatsStore.currentStreak(asOf: now)
        readToday = ReadingStatsStore.units(on: now) > 0

        if let excerpt = Self.excerptOfTheDay(from: library, on: now) {
            passageText = excerpt.text
            passageSource = excerpt.source
        }

        balanceText = LedgerController().state.balanceMinutesText
    }

    private static func greeting(for date: Date) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<12: return "Good morning,"
        case 12..<17: return "Good afternoon,"
        case 17..<22: return "Good evening,"
        default: return "Good evening,"
        }
    }

    private static func excerptOfTheDay(from library: [LibraryEntry], on date: Date) -> (text: String, source: String)? {
        // Deterministic per-day pick using the manifest's precomputed excerpts —
        // no need to load any book's full content for the Home screen.
        let pool = library.filter { ($0.excerpt?.isEmpty == false) }
        guard !pool.isEmpty else { return nil }
        let seed = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        let entry = pool[seed % pool.count]
        guard let text = entry.excerpt else { return nil }
        return (text: text, source: "\(entry.title) · \(entry.author)")
    }
}
