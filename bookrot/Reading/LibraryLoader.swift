import Foundation
import BookrotKit

/// Loads bundled book JSON. For now this reads `sample-library.json` from the
/// app bundle; M4 will generate and bundle the full library in the same format.
enum LibraryLoader {
    /// The bundled library is large (the BSB Bible alone is ~31k verses), so the
    /// decode is cached after the first load to avoid re-parsing ~10 MB of JSON.
    private static var cache: [Book]?

    static func loadBundledBooks() -> [Book] {
        let books = decodedBooks()
        // The long-title test fixture only ships when the hidden developer tools
        // are unlocked (5-tap easter egg in Settings), so it never appears for
        // real users. Re-evaluated each call so toggling dev tools updates it.
        return devToolsUnlocked ? books + [dummyLongTitleBook()] : books
    }

    private static func decodedBooks() -> [Book] {
        if let cache { return cache }
        guard let url = Bundle.main.url(forResource: "sample-library", withExtension: "json") else {
            assertionFailure("sample-library.json missing from app bundle")
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            let books = try JSONDecoder().decode([Book].self, from: data)
            cache = books
            return books
        } catch {
            assertionFailure("Failed to decode bundled library: \(error)")
            return []
        }
    }

    private static var devToolsUnlocked: Bool {
        UserDefaults.standard.bool(forKey: "settings.devToolsUnlocked")
    }

    /// A test fixture with a deliberately long title, used to verify that the
    /// reader's nav title truncates with an ellipsis while keeping the menu.
    private static func dummyLongTitleBook() -> Book {
        let sentence = "All work and no play makes Rob a dull boy."
        func chapter(_ n: Int) -> Chapter {
            let units = (1...24).map { i in
                ReadingUnit(id: "dummy-c\(n)-u\(i)", text: sentence)
            }
            return Chapter(id: "dummy-c\(n)", title: "Chapter \(n)", units: units)
        }
        return Book(
            id: "dummy-long-title",
            title: "The Exceedingly, Unnecessarily, and Comically Long Book Title That Absolutely Must Be Truncated With an Ellipsis",
            author: "Rob Torrance",
            summary: "A rigorous, exhaustive, and frankly concerning study of a single sentence, repeated until the author's grip on reality (and the reader's patience) gives way entirely. A loving nod to a certain snowed-in hotel.",
            coverImageName: nil,
            chapters: [chapter(1), chapter(2)]
        )
    }
}
