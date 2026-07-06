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
    /// Fast id → unit lookup for the current chapter (rebuilt on chapter change),
    /// so crediting a unit by id during a fast scroll burst stays O(1).
    @ObservationIgnored private var unitByID: [String: ReadingUnit] = [:]
    @ObservationIgnored private var paceWarningDismissTask: Task<Void, Never>?
    /// ID of the current chapter's first unread unit. The reader reads this to
    /// decide whether uncounted text sits above the viewport. Recomputed on
    /// credit, chapter change, and restart.
    @ObservationIgnored private(set) var firstUnreadID: String?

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
        indexChapter()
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

    /// Fraction (0…1) of the current chapter's units that have been read, driving
    /// the reader's slim progress bar (replaces the in-text read highlight).
    var chapterProgress: Double {
        let u = chapter.units
        guard !u.isEmpty else { return 0 }
        let read = u.reduce(into: 0) { if progress.isRead($1.id) { $0 += 1 } }
        return Double(read) / Double(u.count)
    }

    func isRead(_ unit: ReadingUnit) -> Bool { progress.isRead(unit.id) }

    // MARK: Scroll-to-read earning

    /// The view reports a unit (by id) whenever it is visible in the reader
    /// viewport. Only seen units are eligible to credit on their way off the top.
    func unitBecameVisible(_ unitID: String) {
        seenUnitIDs.insert(unitID)
    }

    /// The view reports a unit (by id) scrolling fully off the top of the
    /// viewport. If the user's pace is human (≤ 1500 wpm over the recent window),
    /// the unit is marked read (highlight) and credits `secondsPerUnit`;
    /// otherwise it stays unread and a "too fast to count" warning shows.
    /// Re-reading it at normal pace later credits it normally.
    func unitScrolledOffTop(_ unitID: String) {
        // Consume the seen flag: exactly one credit attempt per on-screen pass.
        // A unit lingering above the top would otherwise retry every scroll tick
        // and slowly self-credit as the pace window drains; after a rejection it
        // must come back on screen (be re-read) first.
        guard seenUnitIDs.remove(unitID) != nil, !progress.isRead(unitID),
              let unit = unitByID[unitID] else { return }

        let words = ScrollPaceGuard.wordCount(of: unit.text)
        guard pace.registerRead(words: words) else {
            triggerPaceWarning()
            return
        }

        progress.readUnitIDs.insert(unitID)
        progress.lastReadAt = Date()
        persistProgress()
        balanceSeconds = ledger.credit(units: 1).balanceSeconds
        ReadingStatsStore.record(units: 1)
        recomputeFirstUnread()
        syncShield()
        autoAdvanceIfChapterComplete()
    }

    /// The reader reports, each scroll, whether the first unread unit has
    /// scrolled above the viewport — i.e. there is uncounted text stranded above
    /// the reading position (drives the resume chip). No first-unread unit
    /// (chapter complete) always resolves to false.
    func reportUnreadTextAbove(_ above: Bool) {
        let v = (firstUnreadID != nil) && above
        if unreadTextAbove != v { unreadTextAbove = v }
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

    /// Rebuilds the id → unit lookup and first-unread cache for the current
    /// chapter. Called on init and every chapter change.
    private func indexChapter() {
        unitByID = Dictionary(uniqueKeysWithValues: chapter.units.map { ($0.id, $0) })
        recomputeFirstUnread()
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
        indexChapter()
    }

    private func persistProgress() {
        progress.lastChapterIndex = chapterIndex
        ReadingProgressStore.save(progress, bookID: book.id)
    }
}
