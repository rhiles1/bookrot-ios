import Foundation

/// Anti-farming guard for scroll-to-read: units credit as they scroll off the
/// top of the reader, but only while the recent crediting rate stays at or
/// below a plausible reading speed (default 1500 words per minute). Faster
/// scrolling stops crediting and signals the UI to show a "too fast to count"
/// warning. Pure logic so it's unit-testable; the view model feeds it word
/// counts as units scroll off screen.
public struct ScrollPaceGuard {
    /// Maximum sustained crediting rate, in words per minute.
    public let maxWordsPerMinute: Int
    /// Sliding window length in seconds over which the rate is measured.
    public let window: TimeInterval

    /// Words creditable within any `window`-second span.
    public var windowBudgetWords: Int {
        Int(Double(maxWordsPerMinute) / 60.0 * window)
    }

    private var credited: [(time: Date, words: Int)] = []

    public init(maxWordsPerMinute: Int = 1500, window: TimeInterval = 10) {
        self.maxWordsPerMinute = maxWordsPerMinute
        self.window = window
    }

    /// Registers `words` scrolling off screen at `now`. Returns true when the
    /// unit may credit (and records it), false when crediting it would push the
    /// windowed rate above `maxWordsPerMinute`. Rejected reads are not recorded,
    /// so slowing down naturally resumes crediting as the window drains.
    public mutating func registerRead(words: Int, at now: Date = Date()) -> Bool {
        credited.removeAll { now.timeIntervalSince($0.time) > window }
        let windowed = credited.reduce(0) { $0 + $1.words } + words
        guard windowed <= windowBudgetWords else { return false }
        credited.append((now, words))
        return true
    }

    /// Clears the rolling window (e.g. when entering a new chapter).
    public mutating func reset() { credited.removeAll() }

    /// Whitespace-separated word count used for pace accounting.
    public static func wordCount(of text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }
}
