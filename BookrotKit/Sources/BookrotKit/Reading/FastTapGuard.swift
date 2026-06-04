import Foundation

/// Anti-farming guard: if the user taps units faster than a human could plausibly
/// read them, we stop crediting and signal the UI to prompt "are you actually
/// reading?". Pure logic so it's unit-testable; the view feeds it tap times.
public struct FastTapGuard {
    /// Max taps allowed within `window` before tripping.
    public let maxTaps: Int
    /// Sliding window length in seconds.
    public let window: TimeInterval

    private var recentTaps: [Date] = []

    public init(maxTaps: Int = 4, window: TimeInterval = 3) {
        self.maxTaps = maxTaps
        self.window = window
    }

    /// Registers a tap at `now`. Returns true if this tap is allowed to credit,
    /// false if the burst threshold is exceeded (UI should pause earning + prompt).
    public mutating func registerTap(at now: Date = Date()) -> Bool {
        recentTaps.append(now)
        recentTaps.removeAll { now.timeIntervalSince($0) > window }
        return recentTaps.count <= maxTaps
    }

    /// Clears the rolling window (e.g. after the user dismisses the prompt /
    /// cooldown elapses).
    public mutating func reset() { recentTaps.removeAll() }
}
