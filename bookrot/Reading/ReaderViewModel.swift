import SwiftUI
import BookrotKit

@MainActor
@Observable
final class ReaderViewModel {
    let book: Book
    private(set) var chapterIndex: Int
    private(set) var progress: ReadingProgress
    private(set) var balanceSeconds: Int

    /// Set when the scroll pace guard trips; the view shows a dismissible
    /// "too fast to count" card. Repeat trips keep it alive; it self-dismisses
    /// after `paceWarningDuration` of quiet.
    private(set) var showPaceWarning = false

    /// Unit ID the reader view should scroll to (set by "back to where I left
    /// off"; consumed by the view once the scroll is issued).
    private(set) var pendingScrollTarget: String?

    /// True while the first unread unit sits fully above the viewport — i.e.
    /// there is uncounted text stranded above the reading position. Drives the
    /// floating resume chip.
    private(set) var unreadTextAbove = false

    @ObservationIgnored private let ledger: LedgerController
    @ObservationIgnored private var pace = ScrollPaceGuard()
    /// Units that have actually been visible on screen in the current chapter.
    /// Only seen units can credit when they scroll off the top, so chapter
    /// jumps and programmatic scrolls can't credit skipped text.
    @ObservationIgnored private var seenUnitIDs: Set<String> = []
    @ObservationIgnored private var paceWarningDismissTask: Task<Void, Never>?
    /// Cached ID of the current chapter's first unread unit, so the per-frame
    /// position reports from the view are an O(1) compare. Recomputed on
    /// credit, chapter change, and restart.
    @ObservationIgnored private var firstUnreadID: String?

    private let paceWarningDuration: Duration = .seconds(8)

    init(book: Book, ledger: LedgerController = LedgerController()) {
        self.book = book
        self.ledger = ledger
        let saved = ReadingProgressStore.load(bookID: book.id)
        self.progress = saved
        self.chapterIndex = min(saved.lastChapterIndex, max(0, book.chapters.count - 1))
        self.balanceSeconds = ledger.state.balanceSeconds
        #if DEBUG
        // Dev hook: `-paceWPMOverride N` launch arg tightens the pace cap so the
        // too-fast flow can be exercised at automation speeds.
        let wpmOverride = UserDefaults.standard.integer(forKey: "paceWPMOverride")
        if wpmOverride > 0 { pace = ScrollPaceGuard(maxWordsPerMinute: wpmOverride) }
        #endif
        recomputeFirstUnread()
    }

    var chapter: Chapter { book.chapters[chapterIndex] }
    var canGoPrev: Bool { chapterIndex > 0 }
    var canGoNext: Bool { chapterIndex < book.chapters.count - 1 }

    /// Where to scroll to when first opening the book mid-chapter: the first
    /// unread unit in the saved chapter (so the reader lands on the next thing to
    /// read). `nil` when the chapter is untouched (start at the top) — falls back
    /// to the last unit when the chapter is fully read.
    var resumeUnitID: String? {
        let units = chapter.units
        guard units.contains(where: { progress.isRead($0.id) }) else { return nil }
        return units.first(where: { !progress.isRead($0.id) })?.id ?? units.last?.id
    }

    /// True when every unit in the current chapter has been read.
    var isChapterComplete: Bool {
        let units = chapter.units
        return !units.isEmpty && units.allSatisfy { progress.isRead($0.id) }
    }
    /// Whole-minute display of the running balance, e.g. "15 minutes".
    var balanceText: String { LedgerState.minutesText(balanceSeconds / 60) }

    func isRead(_ unit: ReadingUnit) -> Bool { progress.isRead(unit.id) }

    // MARK: Scroll-to-read earning

    /// The view reports a unit whenever it is visible in the reader viewport.
    /// Only seen units are eligible to credit on their way off the top.
    func unitBecameVisible(_ unit: ReadingUnit) {
        seenUnitIDs.insert(unit.id)
    }

    /// The view reports a unit scrolling fully off the top of the viewport.
    /// If the user's pace is human (≤ 1500 wpm over the recent window), the
    /// unit is marked read (highlight) and credits `secondsPerUnit`; otherwise
    /// it stays unread and a "too fast to count" warning shows. Re-reading it
    /// at normal pace later credits it normally.
    func unitScrolledOffTop(_ unit: ReadingUnit) {
        // Consume the seen flag: exactly one credit attempt per on-screen pass.
        // The scroll view reports frames continuously, so without this a
        // rejected unit sitting above the viewport would retry on every scroll
        // tick and slowly self-credit as the pace window drains. After a
        // rejection the unit must come back on screen (be re-read) first.
        guard seenUnitIDs.remove(unit.id) != nil, !progress.isRead(unit.id) else { return }

        let words = ScrollPaceGuard.wordCount(of: unit.text)
        guard pace.registerRead(words: words) else {
            triggerPaceWarning()
            return
        }

        progress.readUnitIDs.insert(unit.id)
        progress.lastReadAt = Date()
        persistProgress()
        balanceSeconds = ledger.credit(units: 1).balanceSeconds
        ReadingStatsStore.record(units: 1)
        recomputeFirstUnread()
        syncShield()
        autoAdvanceIfChapterComplete()
    }

    /// The view reports each unit's viewport position as frames change. Only
    /// the first unread unit matters here: when it sits above the viewport,
    /// there is uncounted text stranded above the reading position.
    func reportPosition(of unit: ReadingUnit, isAboveViewport: Bool) {
        guard unit.id == firstUnreadID else { return }
        if unreadTextAbove != isAboveViewport { unreadTextAbove = isAboveViewport }
    }

    /// Scrolls the reader back to the first unread unit ("back to where I left
    /// off"). The view consumes `pendingScrollTarget` and performs the scroll.
    func jumpToFirstUnread() {
        guard let id = firstUnreadID else { return }
        pendingScrollTarget = id
        dismissPaceWarning()
    }

    /// Called by the view once the pending scroll has been issued.
    func consumeScrollTarget() {
        pendingScrollTarget = nil
    }

    func dismissPaceWarning() {
        paceWarningDismissTask?.cancel()
        showPaceWarning = false
    }

    private func triggerPaceWarning() {
        showPaceWarning = true
        // Debounce: every rejection while the card is up restarts the clock,
        // so a burst shows one card that stays until things quiet down.
        paceWarningDismissTask?.cancel()
        paceWarningDismissTask = Task { @MainActor [weak self, paceWarningDuration] in
            try? await Task.sleep(for: paceWarningDuration)
            guard !Task.isCancelled else { return }
            self?.showPaceWarning = false
        }
    }

    private func recomputeFirstUnread() {
        firstUnreadID = chapter.units.first { !progress.isRead($0.id) }?.id
        if firstUnreadID == nil { unreadTextAbove = false }
    }

    /// Reconciles the shield with the new balance (unshield + (re)arm once ≥ 1:00
    /// is banked). No-op until Screen Time is authorized and apps are chosen.
    private func syncShield() {
        ScreenTimeController.reconcile()
    }

    /// When the final unit of a chapter is read, advance to the next chapter
    /// after a brief beat so the user sees the last unit register.
    private func autoAdvanceIfChapterComplete() {
        guard canGoNext, isChapterComplete else { return }
        let fromChapter = chapterIndex
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(550))
            // Only advance if still on the same, still-complete chapter.
            guard chapterIndex == fromChapter, canGoNext, isChapterComplete else { return }
            withAnimation(OnboardingTheme.smooth) { goNextChapter() }
        }
    }

    /// Clears all progress for this book so it can be read again from the start.
    /// The minutes earned from the previously read units are debited back
    /// (clamped at zero) so a restart can't be used to re-farm.
    func restart() {
        let count = progress.readUnitIDs.count
        if count > 0 { balanceSeconds = ledger.debit(units: count).balanceSeconds }
        progress.readUnitIDs.removeAll()
        progress.lastReadAt = nil
        chapterIndex = 0
        resetScrollTracking()
        persistProgress()
    }

    func goNextChapter() {
        guard canGoNext else { return }
        chapterIndex += 1
        resetScrollTracking()
        persistProgress()
    }

    func goPrevChapter() {
        guard canGoPrev else { return }
        chapterIndex -= 1
        resetScrollTracking()
        persistProgress()
    }

    /// Jump directly to a chapter (from the menu's chapter picker).
    func goToChapter(_ index: Int) {
        guard index >= 0, index < book.chapters.count, index != chapterIndex else { return }
        chapterIndex = index
        resetScrollTracking()
        persistProgress()
    }

    /// Any chapter change invalidates the seen-set: units of the new chapter
    /// must be seen on screen before an off-top exit can credit them. The pace
    /// window intentionally survives, so chapter-hopping can't reset the cap.
    private func resetScrollTracking() {
        seenUnitIDs.removeAll()
        pendingScrollTarget = nil
        unreadTextAbove = false
        recomputeFirstUnread()
    }

    private func persistProgress() {
        progress.lastChapterIndex = chapterIndex
        ReadingProgressStore.save(progress, bookID: book.id)
    }
}
