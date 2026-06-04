import Foundation

/// Ordered list of onboarding screens. `allCases` defines both order and the
/// total used by the progress bar.
enum OnboardingStep: Int, CaseIterable {
    case welcome                // 1  intro
    case whatIsBookrot          // 2  explainer ("earn screen time by reading")
    case name                   // 3
    case goals                  // 4
    case hours                  // 5  "How long are you on your phone each day?"
    case reading                // 6  "How much do you read now?" (right after hours)
    case howItWorks             // 7  info step right after the sliders
    case apps                   // 8  specific apps (multi-select)
    case reason                 // 9  why hard to put down (multi-select)
    case feeling                // 10 how it leaves you feeling (multi-select)
    case projection             // 11 the hard truth
    case bookGoodNews           // 12 the good news (adjacent to the hard truth)
    case tried                  // 13 what you've tried (multi-select)
    case socialProof            // 14 you're in good company
    case science                // 15 quitting is hard → replace
    case screenTimePermission   // 16
    case appPicker              // 17
    case notificationsPermission// 18
    case paywall                // 19
}

/// Static survey content. Kept here so screens stay declarative.
enum OnboardingContent {
    static let goals = ["Read more books", "Less screen time", "Better focus",
                        "Sleep better", "Learn new things", "Build a habit"]

    /// Specific apps people lose time to (8–9 options).
    static let apps = ["TikTok", "Instagram", "YouTube", "Snapchat",
                       "X (Twitter)", "Reddit", "Facebook", "Netflix", "Games"]

    static let reasons = ["Endless feeds", "Autoplay videos", "Constant notifications",
                          "Boredom", "Habit / reflex", "Fear of missing out",
                          "Dopamine hits", "Procrastination", "Can't stop scrolling"]

    static let feelings = ["Anxious", "Drained", "Distracted", "Guilty", "Numb",
                           "Restless", "Unproductive", "Empty", "Overwhelmed"]

    static let tried = ["Pure willpower", "Deleting apps", "Built-in Screen Time limits",
                        "App timers", "Grayscale mode", "Nothing yet"]
}
