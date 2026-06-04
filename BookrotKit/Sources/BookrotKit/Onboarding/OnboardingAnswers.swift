import Foundation

/// Locally-stored answers from the onboarding survey. Used only to personalize
/// the projection screens; nothing here goes to a server (v1 is local-only).
public struct OnboardingAnswers: Codable, Equatable {
    public var name: String
    public var goals: Set<String>
    public var hoursOnPhonePerDay: Double
    /// Self-reported current reading, as a daily metric (minutes/day).
    public var currentReadingMinutesPerDay: Double
    /// Specific apps the user loses time to (TikTok, YouTube, …). Multi-select.
    public var distractingApps: Set<String>
    /// Why it's hard to put the phone down. Multi-select.
    public var reasonsHardToQuit: Set<String>
    /// How heavy phone use leaves them feeling. Multi-select.
    public var feelings: Set<String>
    /// What they've already tried to cut back. Multi-select.
    public var tried: Set<String>

    public init(name: String = "",
                goals: Set<String> = [],
                hoursOnPhonePerDay: Double = 4,
                currentReadingMinutesPerDay: Double = 15,
                distractingApps: Set<String> = [],
                reasonsHardToQuit: Set<String> = [],
                feelings: Set<String> = [],
                tried: Set<String> = []) {
        self.name = name
        self.goals = goals
        self.hoursOnPhonePerDay = hoursOnPhonePerDay
        self.currentReadingMinutesPerDay = currentReadingMinutesPerDay
        self.distractingApps = distractingApps
        self.reasonsHardToQuit = reasonsHardToQuit
        self.feelings = feelings
        self.tried = tried
    }
}
