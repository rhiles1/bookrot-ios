import Foundation

/// Per-book reading progress: which chapter the user is on and which units they
/// have already read (so re-tapping a read unit never double-credits). Stored
/// locally per book.
public struct ReadingProgress: Codable, Equatable, Sendable {
    public var lastChapterIndex: Int
    public var readUnitIDs: Set<String>
    /// When the user last read (credited) a unit in this book. Drives the
    /// "most recently read" ordering in the library and home. `nil` = never read.
    public var lastReadAt: Date?

    public init(lastChapterIndex: Int = 0,
                readUnitIDs: Set<String> = [],
                lastReadAt: Date? = nil) {
        self.lastChapterIndex = lastChapterIndex
        self.readUnitIDs = readUnitIDs
        self.lastReadAt = lastReadAt
    }

    public func isRead(_ unitID: String) -> Bool { readUnitIDs.contains(unitID) }

    /// True once the user has read at least one unit of this book.
    public var hasStarted: Bool { !readUnitIDs.isEmpty }
}

/// Local persistence for per-book reading progress (standard UserDefaults; not
/// shared with extensions).
public enum ReadingProgressStore {
    private static func key(for bookID: String) -> String { "reading.progress.\(bookID)" }

    public static func load(bookID: String, defaults: UserDefaults = .standard) -> ReadingProgress {
        guard let data = defaults.data(forKey: key(for: bookID)),
              let progress = try? JSONDecoder().decode(ReadingProgress.self, from: data) else {
            return ReadingProgress()
        }
        return progress
    }

    public static func save(_ progress: ReadingProgress, bookID: String, defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(progress) else { return }
        defaults.set(data, forKey: key(for: bookID))
    }
}
