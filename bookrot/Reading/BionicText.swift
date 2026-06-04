import SwiftUI
import UIKit

/// Bionic-reading formatter: bolds the leading "fixation" portion of each word so
/// the eye can hop through text and let the brain fill in the rest. Based on the
/// common ~40% fixation ratio (Renato Casutt's technique), with short words
/// (1–3 letters) always getting one bold letter.
enum BionicText {
    /// Builds an `AttributedString` where the fixation prefix of each word is made
    /// heavier. WHICH letters are bolded is fixed by the standard bionic rule and
    /// never changes; `boldFont` only controls how dark/heavy that fixation looks.
    /// The rest of each word inherits the surrounding font.
    static func attributed(_ text: String, boldFont: Font? = nil) -> AttributedString {
        var result = AttributedString()
        var token = ""

        func flushToken() {
            guard !token.isEmpty else { return }
            result.append(bionicWord(token, boldFont: boldFont))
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

    /// The "Bold strength" slider (0...1) maps to the DARKNESS of the fixation
    /// only. It returns a serif font at the given text style whose weight scales
    /// continuously from a light bold to black — it does not change which letters
    /// are bolded. `nil` strength callers can pass the returned font as `boldFont`.
    static func boldFont(forStrength s: Double, textStyle: UIFont.TextStyle = .body) -> Font {
        let c = min(max(s, 0), 1)
        let weightValue = 0.23 + 0.40 * c          // ~light-bold … ~black
        let base = UIFont.preferredFont(forTextStyle: textStyle)
        let serif = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
        let weighted = serif.addingAttributes([
            .traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight(weightValue)]
        ])
        return Font(UIFont(descriptor: weighted, size: base.pointSize))
    }

    /// Number of leading letters to bold for a word core of `n` letters — the
    /// standard bionic fixation. Fixed; independent of bold strength.
    private static func boldCount(forLetters n: Int) -> Int {
        switch n {
        case 0: return 0
        case 1...3: return 1
        default: return max(1, Int((Double(n) * 0.4).rounded()))
        }
    }

    /// Bolds the leading letters of a single token, skipping any leading
    /// punctuation (e.g. opening quotes) so the fixation lands on real letters.
    private static func bionicWord(_ token: String, boldFont: Font?) -> AttributedString {
        let chars = Array(token)
        guard let firstLetter = chars.firstIndex(where: { $0.isLetter }) else {
            return AttributedString(token)
        }
        // Length of the contiguous letter run that starts the word.
        var coreLen = 0
        var i = firstLetter
        while i < chars.count, chars[i].isLetter { coreLen += 1; i += 1 }

        let boldEnd = firstLetter + boldCount(forLetters: coreLen)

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
