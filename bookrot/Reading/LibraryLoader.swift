import Foundation
import BookrotKit

/// Lightweight per-book metadata from the bundled `library/manifest.json`. Used
/// by the Library / Home lists so we never decode the whole (now ~300-book)
/// library into memory — full `Book` content is loaded lazily per title.
struct LibraryEntry: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let author: String
    let summary: String?
    let coverImageName: String?
    let chapterCount: Int
    let totalUnits: Int
    let excerpt: String?
}

/// Loads the bundled library. The manifest (small) is parsed once; each book's
/// full chapter/unit JSON is loaded on demand when it's opened and cached.
enum LibraryLoader {
    private struct Manifest: Codable {
        let baselineUnitWordCount: Int
        let books: [LibraryEntry]
    }

    private static var manifestCache: [LibraryEntry]?
    private static var bookCache: [String: Book] = [:]

    /// Catalog metadata for every bundled book (plus the dummy test book when
    /// developer tools are unlocked).
    static func entries() -> [LibraryEntry] {
        var list = manifestEntries()
        if devToolsUnlocked { list.append(dummyEntry) }
        return list
    }

    /// Full content for one book, loaded from its per-book JSON on first open.
    static func loadBook(id: String) -> Book? {
        if id == dummyID { return dummyLongTitleBook() }
        if let cached = bookCache[id] { return cached }
        guard let url = resourceURL(id, "json"),
              let data = try? Data(contentsOf: url),
              let book = try? JSONDecoder().decode(Book.self, from: data) else {
            assertionFailure("missing/invalid book json for \(id)")
            return nil
        }
        bookCache[id] = book
        return book
    }

    private static func manifestEntries() -> [LibraryEntry] {
        if let manifestCache { return manifestCache }
        guard let url = resourceURL("manifest", "json"),
              let data = try? Data(contentsOf: url),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: data) else {
            assertionFailure("library/manifest.json missing from app bundle")
            return []
        }
        manifestCache = manifest.books
        return manifest.books
    }

    /// Resources from the synchronized `Resources/library` group are flattened
    /// into the bundle; fall back to the subdirectory lookup just in case.
    private static func resourceURL(_ name: String, _ ext: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: ext)
            ?? Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "library")
    }

    // MARK: - Dummy long-title test book (dev tools only)

    private static let dummyID = "dummy-long-title"

    private static var devToolsUnlocked: Bool {
        UserDefaults.standard.bool(forKey: "settings.devToolsUnlocked")
    }

    private static var dummyEntry: LibraryEntry {
        let book = dummyLongTitleBook()
        return LibraryEntry(id: book.id, title: book.title, author: book.author,
                            summary: book.summary, coverImageName: book.coverImageName,
                            chapterCount: book.chapters.count, totalUnits: book.totalUnits,
                            excerpt: "All work and no play makes Rob a dull boy.")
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
            id: dummyID,
            title: "The Exceedingly, Unnecessarily, and Comically Long Book Title That Absolutely Must Be Truncated With an Ellipsis",
            author: "Rob Torrance",
            summary: "A rigorous, exhaustive, and frankly concerning study of a single sentence, repeated until the author's grip on reality (and the reader's patience) gives way entirely. A loving nod to a certain snowed-in hotel.",
            coverImageName: nil,
            chapters: [chapter(1), chapter(2)]
        )
    }
}
