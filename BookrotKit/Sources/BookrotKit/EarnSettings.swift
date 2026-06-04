import Foundation

/// Tunable earning parameters. Stored (Codable) in the App Group.
public struct EarnSettings: Codable, Equatable {
    /// Seconds credited per reading unit. Default 60 (1 min/unit); can be
    /// lowered (45, 30, 15, 1) to make earning harder.
    public var secondsPerUnit: Int

    /// The computed BSB average verse word count. Defines "one unit" of length
    /// across all non-Bible books (populated by the M4 content pipeline).
    public var baselineUnitWordCount: Int

    public init(secondsPerUnit: Int = 60,
                baselineUnitWordCount: Int = BookrotContent.bsbBaselineUnitWordCount) {
        self.secondsPerUnit = secondsPerUnit
        self.baselineUnitWordCount = baselineUnitWordCount
    }
}
