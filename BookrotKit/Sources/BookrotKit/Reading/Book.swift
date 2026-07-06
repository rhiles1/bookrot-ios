import Foundation

/// A reading unit — the smallest creditable chunk of text. For the Bible this
/// is a verse; for prose it's a sentence-group near the BSB baseline length (M4).
public struct ReadingUnit: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    /// Optional label, e.g. a verse number for scripture.
    public let label: String?
    public let text: String
    /// Whether this unit begins a new paragraph. Lets the reader render prose as
    /// continuous, indented paragraphs (units mid-paragraph flow on) rather than
    /// a block per unit. Encoded compactly (key `p`, omitted when false).
    public let startsParagraph: Bool

    public init(id: String, label: String? = nil, text: String,
                startsParagraph: Bool = false) {
        self.id = id
        self.label = label
        self.text = text
        self.startsParagraph = startsParagraph
    }

    private enum CodingKeys: String, CodingKey {
        case id, label, text
        case startsParagraph = "p"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        text = try c.decode(String.self, forKey: .text)
        startsParagraph = try c.decodeIfPresent(Bool.self, forKey: .startsParagraph) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encodeIfPresent(label, forKey: .label)
        try c.encode(text, forKey: .text)
        // Omit the flag entirely when false to keep the bundled JSON small.
        if startsParagraph { try c.encode(true, forKey: .startsParagraph) }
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
