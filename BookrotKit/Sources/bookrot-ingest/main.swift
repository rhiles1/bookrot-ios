import Foundation
import NaturalLanguage
import BookrotKit

// bookrot-ingest — dev-time content pipeline (M4).
//
// Converts source texts into the reader's `Book` JSON:
//   • Project Gutenberg prose → chapters (per-book heading regex) → reading
//     units of ~baseline words, snapped to sentence boundaries (never split
//     mid-sentence).
//   • BSB Bible → units = verses directly; also computes the baseline unit word
//     count (the BSB average verse length) that defines "one unit" for prose.
//
// Usage: swift run bookrot-ingest <catalog.json> <cacheDir> <outFile.json>

// MARK: - Catalog

struct CatalogEntry: Codable {
    let slug: String
    let title: String
    let author: String
    let type: String                // "gutenberg" | "bible"
    var gutenbergId: Int?
    var url: String?
    var cache: String?
    var chapterPattern: String?
    var minChapterWords: Int?
    var stopAt: String?
    var summary: String?
    var coverUrl: String?           // override; otherwise derived from gutenbergId
}

struct Catalog: Codable { let books: [CatalogEntry] }

// MARK: - Args

let args = CommandLine.arguments
let catalogPath = args.count > 1 ? args[1] : "content/catalog.json"
let cacheDir = args.count > 2 ? args[2] : "content/.cache"
let outPath = args.count > 3 ? args[3] : "bookrot/Resources/sample-library.json"
let generatedSwiftPath = "BookrotKit/Sources/BookrotKit/GeneratedContent.swift"
let coversDir = (outPath as NSString).deletingLastPathComponent + "/covers"

let fm = FileManager.default

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write(Data(("error: " + msg + "\n").utf8))
    exit(1)
}

// MARK: - Helpers

func wordCount(_ s: String) -> Int {
    s.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }).count
}

func collapseWhitespace(_ s: String) -> String {
    s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

/// Strips Project Gutenberg plain-text inline markup so it doesn't render
/// literally in the reader:
///   • `_italic_`  → underscores are italic delimiters; drop them.
///   • `* * *`     → asterisk runs mark an elision/omission; replace with an ellipsis.
func stripInlineMarkup(_ s: String) -> String {
    var out = s
    // Gutenberg block-format markers wrapping letters/alignment, e.g.
    // "/* NIND ... */", "/* RIGHT ... */". Keep the inner text, drop the markers.
    out = out.replacingOccurrences(
        of: "/\\*\\s*(?:NIND|RIGHT|LEFT|CENTER|CENTRE|INDENT|FIRST|HANG)?\\s*",
        with: "", options: .regularExpression)
    out = out.replacingOccurrences(of: "\\s*\\*/", with: "", options: .regularExpression)
    // Runs of 2+ asterisks (optionally space-separated) → "…".
    out = out.replacingOccurrences(of: "\\*(?:\\s*\\*)+", with: "…", options: .regularExpression)
    // Any remaining lone "*" are footnote markers we don't render → drop them.
    out = out.replacingOccurrences(of: "*", with: "")
    // Italic underscores (Gutenberg never uses `_` as a literal in prose).
    out = out.replacingOccurrences(of: "_", with: "")
    return out
}

func slugify(_ s: String) -> String {
    let lower = s.lowercased()
    var out = ""
    var lastDash = false
    for ch in lower {
        if ch.isLetter || ch.isNumber {
            out.append(ch); lastDash = false
        } else if !lastDash {
            out.append("-"); lastDash = true
        }
    }
    return out.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
}

func regex(_ pattern: String) -> NSRegularExpression {
    do { return try NSRegularExpression(pattern: pattern) }
    catch { fail("bad regex \(pattern): \(error)") }
}

/// Whole-line match anchored at the start of the trimmed line.
func matchesHeading(_ line: String, _ re: NSRegularExpression) -> Bool {
    let t = line.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return false }
    let range = NSRange(t.startIndex..<t.endIndex, in: t)
    guard let m = re.firstMatch(in: t, range: range) else { return false }
    return m.range.location == 0
}

func sentences(_ text: String) -> [String] {
    let tokenizer = NLTokenizer(unit: .sentence)
    tokenizer.string = text
    var out: [String] = []
    tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
        let s = text[range].trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.isEmpty { out.append(s) }
        return true
    }
    return out
}

/// Group a chapter body into units near `target` words, ending on sentence
/// boundaries. Paragraphs (blank-line separated) are never merged together.
func makeUnits(body: String, target: Int, idPrefix: String) -> [ReadingUnit] {
    let limit = Double(target) * 1.4
    var units: [ReadingUnit] = []
    var index = 1

    func flush(_ buffer: inout String) {
        let text = collapseWhitespace(stripInlineMarkup(buffer))
        buffer = ""
        guard !text.isEmpty else { return }
        units.append(ReadingUnit(id: "\(idPrefix)/\(index)", text: text))
        index += 1
    }

    let paragraphs = body.components(separatedBy: "\n\n")
    for para in paragraphs {
        let text = collapseWhitespace(para)
        guard !text.isEmpty else { continue }
        var buffer = ""
        var bufferWords = 0
        for sentence in sentences(text) {
            let sw = wordCount(sentence)
            if bufferWords > 0 && Double(bufferWords + sw) > limit {
                flush(&buffer); bufferWords = 0
            }
            buffer += buffer.isEmpty ? sentence : " " + sentence
            bufferWords += sw
            if bufferWords >= target { flush(&buffer); bufferWords = 0 }
        }
        flush(&buffer)
    }
    return units
}

func loadText(entry: CatalogEntry) -> String {
    let cacheName = entry.cache ?? "pg\(entry.gutenbergId ?? 0).txt"
    let cachePath = "\(cacheDir)/\(cacheName)"
    if let data = fm.contents(atPath: cachePath), let s = String(data: data, encoding: .utf8) {
        return s
    }
    // Cache miss → download.
    let urlString: String
    if let u = entry.url { urlString = u }
    else if let id = entry.gutenbergId { urlString = "https://www.gutenberg.org/cache/epub/\(id)/pg\(id).txt" }
    else { fail("no source for \(entry.slug)") }
    guard let url = URL(string: urlString), let data = try? Data(contentsOf: url) else {
        fail("download failed for \(entry.slug) (\(urlString))")
    }
    try? fm.createDirectory(atPath: cacheDir, withIntermediateDirectories: true)
    try? data.write(to: URL(fileURLWithPath: cachePath))
    return String(decoding: data, as: UTF8.self)
}

/// Downloads the book's cover into `coversDir/<slug>.jpg` and returns the slug
/// (the bundle resource name) on success. Project Gutenberg exposes a cover at a
/// predictable URL; the Bible (no gutenbergId/coverUrl) returns nil → the UI
/// shows a gradient placeholder. Cached: skips download if the file exists.
func downloadCover(_ entry: CatalogEntry) -> String? {
    let urlString: String
    if let u = entry.coverUrl { urlString = u }
    else if let id = entry.gutenbergId {
        urlString = "https://www.gutenberg.org/cache/epub/\(id)/pg\(id).cover.medium.jpg"
    } else { return nil }

    let destPath = "\(coversDir)/\(entry.slug).jpg"
    if fm.fileExists(atPath: destPath) { return entry.slug }

    guard let url = URL(string: urlString),
          let data = try? Data(contentsOf: url), !data.isEmpty else {
        print("    ⚠️  no cover for \(entry.slug) (\(urlString))")
        return nil
    }
    try? fm.createDirectory(atPath: coversDir, withIntermediateDirectories: true)
    do { try data.write(to: URL(fileURLWithPath: destPath)); return entry.slug }
    catch { return nil }
}

func stripGutenberg(_ text: String) -> String {
    let lines = text.components(separatedBy: "\n")
    var start = 0, end = lines.count
    for (i, line) in lines.enumerated() {
        if line.contains("*** START OF THE PROJECT GUTENBERG") { start = i + 1 }
        if line.contains("*** END OF THE PROJECT GUTENBERG") { end = i; break }
    }
    return lines[start..<end].joined(separator: "\n")
}

// MARK: - Gutenberg prose

func ingestGutenberg(_ entry: CatalogEntry, target: Int) -> (Book, String) {
    let raw = stripGutenberg(loadText(entry: entry))
    let headingRE = regex(entry.chapterPattern ?? "^$")
    let stopRE = entry.stopAt.map(regex(_:))
    let minWords = entry.minChapterWords ?? 60

    var chapters: [Chapter] = []
    var currentTitle: String? = nil
    var currentLines: [String] = []

    func flushChapter() {
        guard let title = currentTitle else { currentLines = []; return }
        let body = currentLines.joined(separator: "\n")
        guard wordCount(body) >= minWords else { currentLines = []; return }
        let chSlug = slugify(title)
        let idPrefix = "\(entry.slug)/\(chSlug)"
        let units = makeUnits(body: body, target: target, idPrefix: idPrefix)
        guard !units.isEmpty else { currentLines = []; return }
        chapters.append(Chapter(id: idPrefix, title: title, units: units))
        currentLines = []
    }

    for line in raw.components(separatedBy: "\n") {
        // Only honor stopAt once we're past the first real heading, so a table
        // of contents listing "NOTES"/"APPENDIX" up front doesn't end us early.
        if currentTitle != nil, let stop = stopRE, matchesHeading(line, stop) { break }
        if matchesHeading(line, headingRE) {
            flushChapter()
            let cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
            currentTitle = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "]"))
                .trimmingCharacters(in: .whitespaces)
        } else if currentTitle != nil {
            currentLines.append(line)
        }
    }
    flushChapter()

    let book = Book(id: entry.slug,
                    title: entry.title,
                    author: entry.author,
                    summary: entry.summary,
                    coverImageName: downloadCover(entry),
                    chapters: chapters)
    let unitCount = book.totalUnits
    let avg = unitCount > 0
        ? chapters.flatMap { $0.units }.reduce(0) { $0 + wordCount($1.text) } / unitCount
        : 0
    let report = "  \(entry.title): \(chapters.count) chapters, \(unitCount) units (avg \(avg) words/unit)"
    return (book, report)
}

// MARK: - Bible

struct BibleResult { let book: Book; let report: String; let baseline: Int }

func ingestBible(_ entry: CatalogEntry) -> BibleResult {
    let text = loadText(entry: entry)
    let refRE = regex("^(.+?)\\s+(\\d+):(\\d+)$")

    var chapters: [Chapter] = []
    var curKey = ""
    var curTitle = ""
    var curUnits: [ReadingUnit] = []
    var totalWords = 0
    var verseCount = 0

    func flush() {
        guard !curUnits.isEmpty else { return }
        chapters.append(Chapter(id: "\(entry.slug)/\(slugify(curTitle))", title: curTitle, units: curUnits))
        curUnits = []
    }

    for rawLine in text.components(separatedBy: "\n") {
        let parts = rawLine.components(separatedBy: "\t")
        guard parts.count >= 2 else { continue }
        let ref = parts[0].trimmingCharacters(in: .whitespaces)
        let verseText = collapseWhitespace(stripInlineMarkup(parts[1]))
        guard !verseText.isEmpty else { continue }
        let range = NSRange(ref.startIndex..<ref.endIndex, in: ref)
        guard let m = refRE.firstMatch(in: ref, range: range),
              let bookR = Range(m.range(at: 1), in: ref),
              let chapR = Range(m.range(at: 2), in: ref),
              let verseR = Range(m.range(at: 3), in: ref) else { continue }
        let bookName = String(ref[bookR])
        let chapter = String(ref[chapR])
        let verse = String(ref[verseR])
        let key = "\(bookName) \(chapter)"
        if key != curKey {
            flush()
            curKey = key
            curTitle = key
        }
        curUnits.append(ReadingUnit(id: "\(entry.slug)/\(slugify(key))/\(verse)", label: verse, text: verseText))
        totalWords += wordCount(verseText)
        verseCount += 1
    }
    flush()

    let baseline = verseCount > 0 ? Int((Double(totalWords) / Double(verseCount)).rounded()) : 19
    let book = Book(id: entry.slug,
                    title: entry.title,
                    author: entry.author,
                    summary: entry.summary,
                    coverImageName: downloadCover(entry),
                    chapters: chapters)
    let report = "  \(entry.title): \(chapters.count) chapters, \(verseCount) verses (avg \(baseline) words/verse → baseline)"
    return BibleResult(book: book, report: report, baseline: baseline)
}

// MARK: - Run

guard let catalogData = fm.contents(atPath: catalogPath),
      let catalog = try? JSONDecoder().decode(Catalog.self, from: catalogData) else {
    fail("could not read catalog at \(catalogPath)")
}

print("bookrot-ingest — \(catalog.books.count) titles")

var baseline = 19
var booksBySlug: [String: Book] = [:]
var reports: [String] = []

// Pass 1: Bible first (sets the baseline used to size prose units).
for entry in catalog.books where entry.type == "bible" {
    let result = ingestBible(entry)
    baseline = result.baseline
    booksBySlug[entry.slug] = result.book
    reports.append(result.report)
}
print("baseline unit word count (BSB average verse): \(baseline)")

// Pass 2: prose.
for entry in catalog.books where entry.type == "gutenberg" {
    let (book, report) = ingestGutenberg(entry, target: baseline)
    reports.append(report)
    if book.chapters.isEmpty {
        reports.append("    ⚠️  \(entry.slug): NO chapters detected — check chapterPattern")
        continue
    }
    booksBySlug[entry.slug] = book
}

// Emit in catalog order.
let books = catalog.books.compactMap { booksBySlug[$0.slug] }

let encoder = JSONEncoder()
encoder.outputFormatting = [.withoutEscapingSlashes]
guard let json = try? encoder.encode(books) else { fail("encode failed") }
try? fm.createDirectory(atPath: (outPath as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
do { try json.write(to: URL(fileURLWithPath: outPath)) }
catch { fail("write \(outPath): \(error)") }

let generated = """
// Generated by bookrot-ingest (M4 content pipeline). Do not edit by hand.
import Foundation

public enum BookrotContent {
    /// BSB average verse word count — defines "one reading unit" of length for
    /// all non-Bible books. Computed from the bundled Berean Standard Bible.
    public static let bsbBaselineUnitWordCount = \(baseline)
}
"""
try? generated.write(to: URL(fileURLWithPath: generatedSwiftPath), atomically: true, encoding: .utf8)

print("\nReport:")
reports.forEach { print($0) }
let totalUnits = books.reduce(0) { $0 + $1.totalUnits }
print("\nWrote \(books.count) books, \(totalUnits) total units → \(outPath)")
print("Wrote baseline \(baseline) → \(generatedSwiftPath)")
