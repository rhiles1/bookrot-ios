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
        let book: Book
        let readUnits: Int
        let lastReadAt: Date?
        var id: String { book.id }
        var total: Int { book.totalUnits }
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

        let library = LibraryLoader.loadBundledBooks()
        let all = library.map { book -> BookProgress in
            let p = ReadingProgressStore.load(bookID: book.id)
            return BookProgress(book: book, readUnits: p.readUnitIDs.count, lastReadAt: p.lastReadAt)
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

        if let unit = Self.passageOfTheDay(from: library, on: now) {
            passageText = unit.text
            passageSource = unit.source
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

    private static func passageOfTheDay(from library: [Book], on date: Date) -> (text: String, source: String)? {
        guard !library.isEmpty else { return nil }
        // Deterministic per-day pick without flattening the whole library (which
        // is ~52k units once the Bible is bundled): index into book → chapter → unit.
        let seed = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        let book = library[seed % library.count]
        guard !book.chapters.isEmpty else { return nil }
        let chapter = book.chapters[seed % book.chapters.count]
        guard !chapter.units.isEmpty else { return nil }
        let unit = chapter.units[seed % chapter.units.count]
        return (text: unit.text, source: "\(book.title) · \(book.author)")
    }
}
