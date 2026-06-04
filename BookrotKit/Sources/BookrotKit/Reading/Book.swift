import Foundation

/// A reading unit — the smallest tappable, creditable chunk. For the Bible this
/// is a verse; for prose it's a sentence-group near the BSB baseline length (M4).
public struct ReadingUnit: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    /// Optional label, e.g. a verse number for scripture.
    public let label: String?
    public let text: String

    public init(id: String, label: String? = nil, text: String) {
        self.id = id
        self.label = label
        self.text = text
    }
}

public struct Chapter: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let units: [ReadingUnit]

    public init(id: String, title: String, units: [ReadingUnit]) {
        self.id = id
        self.title = title
        self.units = units
    }
}

public struct Book: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let author: String
    /// A short blurb shown on the book's preview screen. Optional for legacy data.
    public let summary: String?
    /// Bundle resource name (without extension) of the cover image, when one was
    /// fetched at ingest. `nil` → the UI shows a styled gradient placeholder.
    public let coverImageName: String?
    public let chapters: [Chapter]

    public init(id: String,
                title: String,
                author: String,
                summary: String? = nil,
                coverImageName: String? = nil,
                chapters: [Chapter]) {
        self.id = id
        self.title = title
        self.author = author
        self.summary = summary
        self.coverImageName = coverImageName
        self.chapters = chapters
    }

    public var totalUnits: Int { chapters.reduce(0) { $0 + $1.units.count } }
}
