import SwiftUI

/// Bionic-reading formatter: bolds the leading "fixation" portion of each word so
/// the eye can hop through text and let the brain fill in the rest. Based on the
/// common ~40% fixation ratio (Renato Casutt's technique), with short words
/// (1–3 letters) always getting one bold letter.
enum BionicText {
    /// Builds an `AttributedString` where the fixation prefix of each word is made
    /// heavy. `ratio` controls how much of each word is bolded (more letters =
    /// stronger), and `boldFont` carries the surrounding text style/design with a
    /// heavier weight. The rest of each word inherits the base font.
    static func attributed(_ text: String, ratio: Double = 0.6, boldFont: Font? = nil) -> AttributedString {
        var result = AttributedString()
        var token = ""

        func flushToken() {
            guard !token.isEmpty else { return }
            result.append(bionicWord(token, ratio: ratio, boldFont: boldFont))
            token = ""
        }

        for ch in text {
            if ch.isWhitespace {
                flushToken()
                result.append(AttributedString(String(ch)))
            } else {
                token.append(ch)
            }
        }
        flushToken()
        return result
    }

    // MARK: Strength mapping (driven by the Settings "Bold strength" slider, 0...1)

    /// Fraction of each word to bold, scaled by the user's strength preference.
    static func ratio(forStrength s: Double) -> Double {
        let c = min(max(s, 0), 1)
        return 0.35 + 0.55 * c            // 0.35 … 0.90
    }

    /// Font weight for the bold prefix, scaled by the user's strength preference.
    static func weight(forStrength s: Double) -> Font.Weight {
        let c = min(max(s, 0), 1)
        let weights: [Font.Weight] = [.semibold, .bold, .heavy, .black]
        let idx = min(weights.count - 1, Int(c * Double(weights.count)))
        return weights[idx]
    }

    /// Number of leading letters to bold for a word core of `n` letters.
    private static func boldCount(forLetters n: Int, ratio: Double) -> Int {
        guard n > 0 else { return 0 }
        return max(1, min(n, Int((Double(n) * ratio).rounded())))
    }

    /// Bolds the leading letters of a single token, skipping any leading
    /// punctuation (e.g. opening quotes) so the fixation lands on real letters.
    private static func bionicWord(_ token: String, ratio: Double, boldFont: Font?) -> AttributedString {
        let chars = Array(token)
        guard let firstLetter = chars.firstIndex(where: { $0.isLetter }) else {
            return AttributedString(token)
        }
        // Length of the contiguous letter run that starts the word.
        var coreLen = 0
        var i = firstLetter
        while i < chars.count, chars[i].isLetter { coreLen += 1; i += 1 }

        let boldEnd = firstLetter + boldCount(forLetters: coreLen, ratio: ratio)

        var prefix = AttributedString(String(chars[0..<firstLetter]))
        var bold = AttributedString(String(chars[firstLetter..<boldEnd]))
        if let boldFont {
            bold.font = boldFont
        } else {
            bold.inlinePresentationIntent = .stronglyEmphasized
        }
        let rest = AttributedString(String(chars[boldEnd...]))

        prefix.append(bold)
        prefix.append(rest)
        return prefix
    }
}
