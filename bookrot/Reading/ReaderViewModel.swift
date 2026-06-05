import SwiftUI
import BookrotKit

@MainActor
@Observable
final class ReaderViewModel {
    let book: Book
    private(set) var chapterIndex: Int
    private(set) var progress: ReadingProgress
    private(set) var balanceSeconds: Int

    /// Set when the fast-tap guard trips; the view shows a "slow down" prompt.
    var showComprehensionPrompt = false

    @ObservationIgnored private let ledger: LedgerController
    @ObservationIgnored private var fastTap = FastTapGuard()
    @ObservationIgnored private var earningPausedUntil: Date?

    init(book: Book, ledger: LedgerController = LedgerController()) {
        self.book = book
        self.ledger = ledger
        let saved = ReadingProgressStore.load(bookID: book.id)
        self.progress = saved
        self.chapterIndex = min(saved.lastChapterIndex, max(0, book.chapters.count - 1))
        self.balanceSeconds = ledger.state.balanceSeconds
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

    func tapUnit(_ unit: ReadingUnit) {
        // Already read: tapping again un-selects it and reverses the credit.
        if progress.isRead(unit.id) {
            progress.readUnitIDs.remove(unit.id)
            persistProgress()
            balanceSeconds = ledger.debit(units: 1).balanceSeconds
            ReadingStatsStore.remove(units: 1)
            return
        }

        // Respect an active cooldown from a prior fast-tap trip.
        if let until = earningPausedUntil, Date() < until { return }
        earningPausedUntil = nil

        // Comprehension guard: bursts beyond a human reading pace don't farm.
        guard fastTap.registerTap() else {
            showComprehensionPrompt = true
            earningPausedUntil = Date().addingTimeInterval(5)
            return
        }

        progress.readUnitIDs.insert(unit.id)
        progress.lastReadAt = Date()
        persistProgress()
        balanceSeconds = ledger.credit(units: 1).balanceSeconds
        ReadingStatsStore.record(units: 1)
        syncShield()
        autoAdvanceIfChapterComplete()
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

    func dismissComprehensionPrompt() {
        showComprehensionPrompt = false
        fastTap.reset()
        earningPausedUntil = nil
    }

    /// Clears all progress for this book so it can be read again from the start.
    /// Mirrors un-selecting every read unit: the minutes earned from those units
    /// are debited back (clamped at zero) so a restart can't be used to re-farm.
    func restart() {
        let count = progress.readUnitIDs.count
        if count > 0 { balanceSeconds = ledger.debit(units: count).balanceSeconds }
        progress.readUnitIDs.removeAll()
        progress.lastReadAt = nil
        chapterIndex = 0
        persistProgress()
    }

    func goNextChapter() {
        guard canGoNext else { return }
        chapterIndex += 1
        persistProgress()
    }

    func goPrevChapter() {
        guard canGoPrev else { return }
        chapterIndex -= 1
        persistProgress()
    }

    /// Jump directly to a chapter (from the menu's chapter picker).
    func goToChapter(_ index: Int) {
        guard index >= 0, index < book.chapters.count, index != chapterIndex else { return }
        chapterIndex = index
        persistProgress()
    }

    private func persistProgress() {
        progress.lastChapterIndex = chapterIndex
        ReadingProgressStore.save(progress, bookID: book.id)
    }
}
