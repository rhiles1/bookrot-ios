import Foundation
import NaturalLanguage
import BookrotKit

// bookrot-ingest — dev-time content pipeline (M4 / Phase 5).
//
// Converts source texts into the reader's `Book` JSON:
//   • Project Gutenberg prose → chapters (per-book heading regex, with built-in
//     fallbacks) → reading units of ~baseline words, snapped to sentence
//     boundaries (never split mid-sentence).
//   • BSB Bible → units = verses directly; also computes the baseline unit word
//     count (the BSB average verse length) that defines "one unit" for prose.
//
// Output (for a large, lazily-loaded library):
//   • <out>/library/<slug>.json   — the full Book (loaded only when opened).
//   • <out>/library/manifest.json — lightweight per-book summaries + an excerpt,
//     used by the Library/Home lists without decoding every book.
//   • <out>/covers/<slug>.jpg     — cover art (loose bundle resources).
//
// Usage: swift run bookrot-ingest <catalog.json> <cacheDir> <outDir>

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

// MARK: - Manifest (lightweight, loaded eagerly by the app)

struct BookSummary: Codable {
    let id: String
    let title: String
    let author: String
    let summary: String?
    let coverImageName: String?
    let chapterCount: Int
    let totalUnits: Int
    let excerpt: String?            // a short representative passage for Home
}

struct Manifest: Codable {
    let baselineUnitWordCount: Int
    let books: [BookSummary]
}

// MARK: - Args

let args = CommandLine.arguments
let catalogPath = args.count > 1 ? args[1] : "content/catalog.json"
let cacheDir = args.count > 2 ? args[2] : "content/.cache"
let outDir = args.count > 3 ? args[3] : "bookrot/Resources"
let libraryDir = outDir + "/library"
let coversDir = outDir + "/covers"
let manifestPath = libraryDir + "/manifest.json"
let generatedSwiftPath = "BookrotKit/Sources/BookrotKit/GeneratedContent.swift"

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
    out = out.replacingOccurrences(
        of: "/\\*\\s*(?:NIND|RIGHT|LEFT|CENTER|CENTRE|INDENT|FIRST|HANG)?\\s*",
        with: "", options: .regularExpression)
    out = out.replacingOccurrences(of: "\\s*\\*/", with: "", options: .regularExpression)
    out = out.replacingOccurrences(of: "\\*(?:\\s*\\*)+", with: "…", options: .regularExpression)
    out = out.replacingOccurrences(of: "*", with: "")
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
    // Set at the top of each source paragraph; consumed by the first unit that
    // actually flushes within it, so the reader can render real paragraphs.
    var pendingParagraphStart = false

    func flush(_ buffer: inout String) {
        let text = collapseWhitespace(stripInlineMarkup(buffer))
        buffer = ""
        guard !text.isEmpty else { return }
        units.append(ReadingUnit(id: "\(idPrefix)/\(index)", text: text,
                                 startsParagraph: pendingParagraphStart))
        pendingParagraphStart = false
        index += 1
    }

    let paragraphs = body.components(separatedBy: "\n\n")
    for para in paragraphs {
        let text = collapseWhitespace(para)
        guard !text.isEmpty else { continue }
        pendingParagraphStart = true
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

/// Loads source text from cache, or downloads it. Returns nil on failure (the
/// book is skipped) so one bad URL never aborts a 300-book run. Retries twice
/// with a short backoff.
var lastLoadWasDownload = false

/// Normalizes line endings to `\n`. Gutenberg sources are CRLF, so paragraph
/// boundaries appear as `\r\n\r\n`; without this, blank-line paragraph splits
/// (and thus `startsParagraph`) never fire.
func normalizeNewlines(_ s: String) -> String {
    s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
}

func loadText(entry: CatalogEntry) -> String? {
    lastLoadWasDownload = false
    let cacheName = entry.cache ?? "pg\(entry.gutenbergId ?? 0).txt"
    let cachePath = "\(cacheDir)/\(cacheName)"
    if let data = fm.contents(atPath: cachePath), let s = String(data: data, encoding: .utf8) {
        return normalizeNewlines(s)
    }
    let urlString: String
    if let u = entry.url { urlString = u }
    else if let id = entry.gutenbergId { urlString = "https://www.gutenberg.org/cache/epub/\(id)/pg\(id).txt" }
    else { print("    ⚠️  no source for \(entry.slug)"); return nil }
    guard let url = URL(string: urlString) else { return nil }

    for attempt in 1...3 {
        if let data = try? Data(contentsOf: url), data.count > 1000 {
            try? fm.createDirectory(atPath: cacheDir, withIntermediateDirectories: true)
            try? data.write(to: URL(fileURLWithPath: cachePath))
            lastLoadWasDownload = true
            return normalizeNewlines(String(decoding: data, as: UTF8.self))
        }
        if attempt < 3 { Thread.sleep(forTimeInterval: Double(attempt) * 1.5) }
    }
    print("    ⚠️  download failed for \(entry.slug) (\(urlString))")
    return nil
}

/// Downloads the book's cover into `coversDir/<slug>.jpg` and returns the slug
/// (the bundle resource name) on success. Cached: skips download if it exists.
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
        print("    ⚠️  no cover for \(entry.slug)")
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

/// A detected chapter before its body is tokenized into units. Splitting on
/// headings is cheap; we only build units for the scheme we actually keep.
struct RawChapter { let title: String; let body: String; var words: Int { wordCount(body) } }

/// Splits text into chapters using a single heading regex. Chapters whose body
/// is shorter than `minWords` are dropped (drops a stray heading / front matter).
func splitChapters(rawLines: [String],
                   headingRE: NSRegularExpression,
                   stopRE: NSRegularExpression?,
                   minWords: Int) -> [RawChapter] {
    var chapters: [RawChapter] = []
    var currentTitle: String? = nil
    var currentLines: [String] = []

    func flush() {
        guard let title = currentTitle else { currentLines = []; return }
        let body = currentLines.joined(separator: "\n")
        if wordCount(body) >= minWords { chapters.append(RawChapter(title: title, body: body)) }
        currentLines = []
    }

    for line in rawLines {
        if currentTitle != nil, let stop = stopRE, matchesHeading(line, stop) { break }
        if matchesHeading(line, headingRE) {
            flush()
            let cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
            currentTitle = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "]"))
                .trimmingCharacters(in: .whitespaces)
        } else if currentTitle != nil {
            currentLines.append(line)
        }
    }
    flush()
    return chapters
}

func medianWords(_ chapters: [RawChapter]) -> Int {
    guard !chapters.isEmpty else { return 0 }
    let counts = chapters.map(\.words).sorted()
    return counts[counts.count / 2]
}

/// Builds final `Chapter`s (with units) from raw splits, assigning globally
/// unique id prefixes even when chapter titles collide.
func buildChapters(_ raws: [RawChapter], slug: String, target: Int) -> [Chapter] {
    raws.enumerated().compactMap { i, rc in
        let base = slugify(rc.title)
        let chSlug = base.isEmpty ? "ch\(i + 1)" : base
        let idPrefix = "\(slug)/\(chSlug)-\(i + 1)"
        let units = makeUnits(body: rc.body, target: target, idPrefix: idPrefix)
        return units.isEmpty ? nil : Chapter(id: idPrefix, title: rc.title, units: units)
    }
}

/// Built-in fallback heading candidates. We try each, then keep the finest
/// scheme whose chapters are still real-sized (see `ingestGutenberg`). Patterns
/// must NOT match ordinary prose lines — e.g. a bare-roman pattern that allowed
/// trailing text would match every sentence starting with "I ".
let fallbackPatterns: [String] = [
    // CHAPTER 1 / CHAPTER I [optional title]
    "(?i)^(chapter|chap\\.?)\\s+([0-9]+|[ivxlcdm]+)\\b.*$",
    // BOOK/PART/ACT/CANTO/STAVE/LETTER/SCENE 1 / I
    "(?i)^(book|part|act|canto|stave|letter|scene)\\s+([0-9]+|[ivxlcdm]+)\\b.*$",
    // ROMAN. Title — e.g. "I. SILVER BLAZE" / "IV. The Five Orange Pips" (story
    // collections). The mandatory period after the numeral is what keeps this
    // from matching ordinary prose lines like "I have a plan."
    "^[IVXLCDM]{1,7}\\.\\s+[A-Z].{1,70}$",
    // A bare roman numeral alone on its line — e.g. Treasure Island's "I".
    "^[IVXLCDM]{1,7}\\.?$",
    // A bare arabic number alone on its line.
    "^[0-9]{1,3}\\.?$",
]

/// A real prose chapter is rarely shorter than this; schemes whose median
/// chapter is smaller are almost always a bare-numeral pattern matching stray
/// lines (page numbers, verse numbers), so we reject them.
let minMedianChapterWords = 600

func ingestGutenberg(_ entry: CatalogEntry, target: Int) -> (Book, String)? {
    guard let text = loadText(entry: entry) else { return nil }
    let raw = stripGutenberg(text)
    let rawLines = raw.components(separatedBy: "\n")
    let stopRE = entry.stopAt.map(regex(_:))
    let minWords = entry.minChapterWords ?? 60

    var chosen: [RawChapter] = []

    // 1. A curated per-book pattern is authoritative when it yields ≥3 chapters.
    if let p = entry.chapterPattern, !p.isEmpty {
        let ch = splitChapters(rawLines: rawLines, headingRE: regex(p), stopRE: stopRE, minWords: minWords)
        if ch.count >= 3 { chosen = ch }
    }

    // 2. Otherwise try fallbacks and keep the FINEST scheme whose chapters are
    //    still real-sized (median ≥ ~600 words) — this gives correct granularity
    //    for true chapters while rejecting spurious over-splitting.
    if chosen.isEmpty {
        for pattern in fallbackPatterns {
            let ch = splitChapters(rawLines: rawLines, headingRE: regex(pattern), stopRE: stopRE, minWords: minWords)
            guard ch.count >= 3, medianWords(ch) >= minMedianChapterWords else { continue }
            if ch.count > chosen.count { chosen = ch }
        }
    }

    // 3. Last resort: whole text as one chapter (poetry, single essays, oddly
    //    formatted texts) — so every catalog title still ships and is readable.
    if chosen.isEmpty {
        let body = rawLines.joined(separator: "\n")
        if wordCount(body) >= minWords {
            chosen = [RawChapter(title: entry.title, body: body)]
        }
    }

    let built = buildChapters(chosen, slug: entry.slug, target: target)
    guard !built.isEmpty else { return nil }

    let book = Book(id: entry.slug,
                    title: entry.title,
                    author: entry.author,
                    summary: entry.summary,
                    coverImageName: downloadCover(entry),
                    chapters: built)
    let unitCount = book.totalUnits
    let avg = unitCount > 0
        ? built.flatMap { $0.units }.reduce(0) { $0 + wordCount($1.text) } / unitCount
        : 0
    let report = "  \(entry.title): \(built.count) chapters, \(unitCount) units (avg \(avg) words/unit)"
    return (book, report)
}

// MARK: - Bible

struct BibleResult { let book: Book; let report: String; let baseline: Int }

func ingestBible(_ entry: CatalogEntry) -> BibleResult? {
    guard let text = loadText(entry: entry) else { return nil }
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
        curUnits.append(ReadingUnit(id: "\(entry.slug)/\(slugify(key))/\(verse)", label: verse, text: verseText,
                                    startsParagraph: true))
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

// MARK: - Output helpers

/// A short representative passage for the Home "Excerpt of the day" — the first
/// reasonably-sized unit, trimmed to a sentence near ~240 chars.
func excerpt(for book: Book) -> String? {
    let units = book.chapters.flatMap { $0.units }
    guard let unit = units.first(where: { $0.text.count >= 60 }) ?? units.first else { return nil }
    let text = unit.text
    if text.count <= 280 { return text }
    let prefix = String(text.prefix(260))
    if let dot = prefix.lastIndex(where: { ".!?".contains($0) }) {
        return String(prefix[...dot])
    }
    return prefix + "…"
}

let encoder = JSONEncoder()
encoder.outputFormatting = [.withoutEscapingSlashes]

func writeBook(_ book: Book) {
    guard let data = try? encoder.encode(book) else { return }
    try? fm.createDirectory(atPath: libraryDir, withIntermediateDirectories: true)
    try? data.write(to: URL(fileURLWithPath: "\(libraryDir)/\(book.id).json"))
}

func summary(for book: Book) -> BookSummary {
    BookSummary(id: book.id,
                title: book.title,
                author: book.author,
                summary: book.summary,
                coverImageName: book.coverImageName,
                chapterCount: book.chapters.count,
                totalUnits: book.totalUnits,
                excerpt: excerpt(for: book))
}

// MARK: - Run

guard let catalogData = fm.contents(atPath: catalogPath),
      let catalog = try? JSONDecoder().decode(Catalog.self, from: catalogData) else {
    fail("could not read catalog at \(catalogPath)")
}

print("bookrot-ingest — \(catalog.books.count) titles")

var baseline = 19
var summaries: [String: BookSummary] = [:]
var reports: [String] = []
var skipped: [String] = []

// Pass 1: Bible first (sets the baseline used to size prose units).
for entry in catalog.books where entry.type == "bible" {
    guard let result = ingestBible(entry) else { skipped.append(entry.slug); continue }
    baseline = result.baseline
    writeBook(result.book)
    summaries[entry.slug] = summary(for: result.book)
    reports.append(result.report)
}
print("baseline unit word count (BSB average verse): \(baseline)")

// Pass 2: prose. Each book is independent; failures are skipped, not fatal.
var processed = 0
for entry in catalog.books where entry.type == "gutenberg" {
    processed += 1
    guard let (book, report) = ingestGutenberg(entry, target: baseline) else {
        skipped.append(entry.slug)
        reports.append("    ⚠️  \(entry.slug): skipped (no text or no chapters)")
        continue
    }
    writeBook(book)
    summaries[entry.slug] = summary(for: book)
    reports.append(report)
    if processed % 25 == 0 {
        FileHandle.standardError.write(Data("  …processed \(processed) prose titles\n".utf8))
    }
    // Be polite to Gutenberg between live downloads (cached titles are instant).
    if lastLoadWasDownload { Thread.sleep(forTimeInterval: 0.25) }
}

// Emit manifest in catalog order.
let orderedSummaries = catalog.books.compactMap { summaries[$0.slug] }
let manifest = Manifest(baselineUnitWordCount: baseline, books: orderedSummaries)
guard let manifestData = try? encoder.encode(manifest) else { fail("manifest encode failed") }
try? fm.createDirectory(atPath: libraryDir, withIntermediateDirectories: true)
do { try manifestData.write(to: URL(fileURLWithPath: manifestPath)) }
catch { fail("write \(manifestPath): \(error)") }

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
let totalUnits = orderedSummaries.reduce(0) { $0 + $1.totalUnits }
print("\nWrote \(orderedSummaries.count) books, \(totalUnits) total units → \(libraryDir)")
if !skipped.isEmpty {
    print("Skipped \(skipped.count): \(skipped.joined(separator: ", "))")
}
print("Wrote manifest → \(manifestPath)")
print("Wrote baseline \(baseline) → \(generatedSwiftPath)")
