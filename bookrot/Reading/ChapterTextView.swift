import SwiftUI
import UIKit
import BookrotKit

/// A chapter rendered as continuous, book-style prose via TextKit. Units flow
/// together into real paragraphs (indent + spacing at paragraph starts) instead
/// of a block per unit, while each unit's character range is tracked so the
/// scroll-to-read earning stays exactly per-unit:
///   • as text scrolls past the top edge, the units that crossed are reported
///     `visible` then `offTop` (in order) — the view model's pace guard then
///     credits them or shows the "too fast" card.
/// Verses (labeled units) keep a numbered, non-indented layout. Read units get a
/// soft accent highlight rather than a full recolor.
struct ChapterTextView: UIViewRepresentable {
    let units: [ReadingUnit]
    let title: String
    let bionic: Bool
    /// Only the centered chapter tracks/credits; neighbours render but stay inert.
    let isActive: Bool
    let interactionReady: Bool
    let topInset: CGFloat
    let bottomInset: CGFloat
    /// First-unread unit to scroll to on the initial appearance (resume). Applied
    /// once; nil for chapters reached by navigation.
    let resumeUnitID: String?
    /// "Back to where I left off" target; consumed after the scroll is issued.
    let scrollTarget: String?
    /// The current chapter's first unread unit (for the "uncounted text above"
    /// chip). A live getter, not a snapshot: within a fast scroll burst the units
    /// just credited must be reflected immediately, or the chip flickers on.
    let firstUnreadID: () -> String?

    let onVisible: (String) -> Void
    let onOffTop: (String) -> Void
    let onUnreadAbove: (Bool) -> Void
    let onConsumedScrollTarget: () -> Void

    func makeUIView(context: Context) -> PagingTextView {
        let tv = PagingTextView()
        tv.isEditable = false
        tv.isSelectable = false
        tv.backgroundColor = .clear
        tv.showsVerticalScrollIndicator = false
        tv.alwaysBounceVertical = true
        tv.contentInsetAdjustmentBehavior = .never
        tv.delegate = context.coordinator
        context.coordinator.textView = tv
        return tv
    }

    func updateUIView(_ tv: PagingTextView, context: Context) {
        let coord = context.coordinator
        coord.parent = self
        // Bar heights; PagingTextView adds the safe-area insets on top so resting
        // content clears the always-visible top/bottom bars.
        tv.barTopInset = topInset
        tv.barBottomInset = bottomInset
        tv.setNeedsLayout()

        // Rebuild the attributed content only when the chapter or bionic mode
        // changes (cheap identity check), not on every read-state update.
        let signature = "\(units.first?.id ?? "")|\(units.count)|\(bionic)"
        if coord.contentSignature != signature {
            coord.build(units: units, title: title, bionic: bionic)
            coord.contentSignature = signature
            coord.didInitialScroll = false
            coord.lastAppliedTarget = nil
        }

        // Initial resume scroll (once), only for the active chapter.
        if isActive, !coord.didInitialScroll {
            coord.didInitialScroll = true
            if let resumeUnitID {
                DispatchQueue.main.async { coord.scroll(to: resumeUnitID, animated: false) }
            } else {
                coord.lastTopChar = 0
            }
        }

        // "Back to where I left off" jump (apply each time the target changes).
        if isActive, let scrollTarget, scrollTarget != coord.lastAppliedTarget {
            coord.lastAppliedTarget = scrollTarget
            DispatchQueue.main.async {
                coord.scroll(to: scrollTarget, animated: true)
                onConsumedScrollTarget()
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    // MARK: - Coordinator

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: ChapterTextView
        weak var textView: PagingTextView?

        var contentSignature = ""
        var didInitialScroll = false
        var lastAppliedTarget: String?

        /// Character index at the top edge on the previous scroll event; crossings
        /// are computed relative to it so both forward and backward scrolls behave.
        var lastTopChar = 0
        var isProgrammaticScroll = false

        // Unit geometry, in document order (ascending ranges).
        private var unitIDs: [String] = []
        private var unitUpper: [Int] = []          // range.upperBound per unit
        private var rangeByID: [String: NSRange] = [:]

        init(_ parent: ChapterTextView) { self.parent = parent }

        // MARK: Build

        func build(units: [ReadingUnit], title: String, bionic: Bool) {
            guard let tv = textView else { return }
            unitIDs.removeAll(keepingCapacity: true)
            unitUpper.removeAll(keepingCapacity: true)
            rangeByID.removeAll(keepingCapacity: true)

            let base = UIFont.preferredFont(forTextStyle: .body)
            let serifDesc = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
            let bodyFont = UIFont(descriptor: serifDesc, size: base.pointSize)
            let boldDesc = serifDesc.addingAttributes(
                [.traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.bold]])
            let boldFont = UIFont(descriptor: boldDesc, size: base.pointSize)
            let bodyAttrs: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: UIColor.label]
            let accent = UIColor(OnboardingTheme.accent)

            let out = NSMutableAttributedString()

            // Title heading.
            let titleFont = UIFont(descriptor:
                (base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor)
                    .addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.bold]]),
                size: base.pointSize + 8)
            let titleStyle = NSMutableParagraphStyle()
            titleStyle.paragraphSpacing = 14
            titleStyle.lineBreakMode = .byWordWrapping
            out.append(NSAttributedString(string: title + "\n", attributes: [
                .font: titleFont, .foregroundColor: UIColor.label, .paragraphStyle: titleStyle,
            ]))

            func bodyString(_ text: String) -> NSAttributedString {
                bionic ? Self.bionic(text, body: bodyFont, bold: boldFont, color: .label)
                       : NSAttributedString(string: text, attributes: bodyAttrs)
            }

            var i = 0
            var isFirstParagraph = true
            while i < units.count {
                let paraStart = out.length
                let head = units[i]

                func appendUnit(_ unit: ReadingUnit, separator: String?) {
                    if let separator { out.append(NSAttributedString(string: separator, attributes: bodyAttrs)) }
                    let start = out.length
                    if let label = unit.label {
                        out.append(NSAttributedString(string: label + " ", attributes: [
                            .font: boldFont, .foregroundColor: accent,
                        ]))
                    }
                    out.append(bodyString(unit.text))
                    let range = NSRange(location: start, length: out.length - start)
                    rangeByID[unit.id] = range
                    unitIDs.append(unit.id)
                    unitUpper.append(range.upperBound)
                }

                appendUnit(head, separator: out.length > 0 ? "\n" : nil)
                var j = i + 1
                while j < units.count, !units[j].startsParagraph {
                    appendUnit(units[j], separator: " ")
                    j += 1
                }

                // One paragraph style across the whole paragraph.
                let style = NSMutableParagraphStyle()
                style.lineSpacing = 5
                style.lineBreakMode = .byWordWrapping
                let isVerse = head.label != nil
                if isVerse {
                    style.paragraphSpacing = 4
                } else {
                    style.paragraphSpacingBefore = isFirstParagraph ? 0 : 11
                    style.firstLineHeadIndent = isFirstParagraph ? 0 : 22
                }
                out.addAttribute(.paragraphStyle, value: style,
                                 range: NSRange(location: paraStart, length: out.length - paraStart))
                isFirstParagraph = false
                i = j
            }

            // End-of-chapter footer (not a tracked unit).
            let footStyle = NSMutableParagraphStyle()
            footStyle.alignment = .center
            footStyle.paragraphSpacingBefore = 40
            out.append(NSAttributedString(string: "\n❧\n", attributes: [
                .font: UIFont(descriptor: serifDesc, size: base.pointSize + 2),
                .foregroundColor: UIColor.tertiaryLabel, .paragraphStyle: footStyle,
            ]))

            tv.attributedText = out
            tv.layoutIfNeeded()
            lastTopChar = 0
        }

        /// Bionic-bolds the leading fixation of each word at the NSAttributedString
        /// level (TextKit can't consume SwiftUI's AttributedString).
        static func bionic(_ text: String, body: UIFont, bold: UIFont, color: UIColor) -> NSAttributedString {
            let out = NSMutableAttributedString()
            let plain: [NSAttributedString.Key: Any] = [.font: body, .foregroundColor: color]
            let strong: [NSAttributedString.Key: Any] = [.font: bold, .foregroundColor: color]
            for token in text.split(separator: " ", omittingEmptySubsequences: false) {
                if token.isEmpty { out.append(NSAttributedString(string: " ", attributes: plain)); continue }
                let chars = Array(token)
                if let first = chars.firstIndex(where: { $0.isLetter }) {
                    var core = 0, k = first
                    while k < chars.count, chars[k].isLetter { core += 1; k += 1 }
                    let boldLen: Int = core <= 3 ? 1 : max(1, Int((Double(core) * 0.4).rounded()))
                    let boldEnd = first + boldLen
                    out.append(NSAttributedString(string: String(chars[0..<boldEnd]), attributes: strong))
                    out.append(NSAttributedString(string: String(chars[boldEnd...]), attributes: plain))
                } else {
                    out.append(NSAttributedString(string: String(token), attributes: plain))
                }
                out.append(NSAttributedString(string: " ", attributes: plain))
            }
            if out.length > 0 { out.deleteCharacters(in: NSRange(location: out.length - 1, length: 1)) }
            return out
        }

        // MARK: Scrolling / crossing detection

        func topChar(_ tv: UITextView) -> Int {
            let y = tv.contentOffset.y + tv.textContainerInset.top
            let p = CGPoint(x: tv.textContainerInset.left + 1, y: max(0, y) + 1)
            let g = tv.layoutManager.glyphIndex(for: p, in: tv.textContainer)
            return tv.layoutManager.characterIndexForGlyph(at: g)
        }

        /// Number of units whose text has fully passed above `char` (upperBound ≤ char).
        private func unitsPassed(_ char: Int) -> Int {
            var lo = 0, hi = unitUpper.count
            while lo < hi { let m = (lo + hi) / 2; if unitUpper[m] <= char { lo = m + 1 } else { hi = m } }
            return lo
        }

        func scroll(to unitID: String, animated: Bool) {
            guard let tv = textView, let r = rangeByID[unitID] else { return }
            let glyphRange = tv.layoutManager.glyphRange(forCharacterRange: r, actualCharacterRange: nil)
            let rect = tv.layoutManager.boundingRect(forGlyphRange: glyphRange, in: tv.textContainer)
            let maxY = max(0, tv.contentSize.height - tv.bounds.height + tv.textContainerInset.bottom)
            let y = min(max(rect.minY, 0), maxY)
            isProgrammaticScroll = true
            tv.setContentOffset(CGPoint(x: 0, y: y), animated: animated)
            if !animated {
                isProgrammaticScroll = false
                let top = topChar(tv)
                lastTopChar = top
                updateChip(topChar: top)
            }
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard let tv = textView, parent.isActive, parent.interactionReady, !isProgrammaticScroll else { return }
            let newTop = topChar(tv)

            let oldCount = unitsPassed(lastTopChar)
            let newCount = unitsPassed(newTop)
            if newCount > oldCount {
                for idx in oldCount..<newCount {
                    let id = unitIDs[idx]
                    parent.onVisible(id)
                    parent.onOffTop(id)
                }
            }

            updateChip(topChar: newTop)
            lastTopChar = newTop
        }

        func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
            guard let tv = textView else { return }
            isProgrammaticScroll = false
            let top = topChar(tv)
            lastTopChar = top
            // A jump suppresses live scroll events, so refresh the chip here.
            updateChip(topChar: top)
        }

        /// Resume chip: is the first unread unit now above the top edge? Reads the
        /// live first-unread id so units credited earlier in this same scroll
        /// event are already accounted for (no flicker as you read normally).
        private func updateChip(topChar top: Int) {
            if let fu = parent.firstUnreadID(), let r = rangeByID[fu] {
                parent.onUnreadAbove(r.upperBound <= top)
            } else {
                parent.onUnreadAbove(false)
            }
        }
    }
}

/// UITextView that insets its text clear of the always-visible top/bottom bars
/// (bar height + the device safe area, so nothing hides behind the status bar or
/// the bars) and keeps a tall bottom inset so the final passage can scroll all
/// the way to the top edge (and be credited) before the content ends.
final class PagingTextView: UITextView {
    var barTopInset: CGFloat = 0
    var barBottomInset: CGFloat = 0

    override func layoutSubviews() {
        super.layoutSubviews()
        let top = safeAreaInsets.top + barTopInset + 8
        let desired = UIEdgeInsets(top: top, left: 18, bottom: 24, right: 18)
        if textContainerInset != desired { textContainerInset = desired }

        // Leave at least a full screen below the last line so it can reach the
        // top, but never less than the bottom bar + home-indicator clearance.
        let target = max(bounds.height * 0.9, safeAreaInsets.bottom + barBottomInset + 12)
        if abs(contentInset.bottom - target) > 1 { contentInset.bottom = target }
    }
}
