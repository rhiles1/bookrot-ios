import SwiftUI
import BookrotKit

struct ReaderView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var vm: ReaderViewModel
    @AppStorage("settings.bionicReading") private var bionicReading = false
    @State private var showSummary = false
    @State private var confirmRestart = false

    /// Constant insets reserved for the chrome so the page text sits clear of the
    /// top/bottom bars.
    private let topBarHeight: CGFloat = 50
    private let bottomBarHeight: CGFloat = 64

    /// Briefly false right after the view appears so the initial layout and the
    /// resume auto-scroll can't register units as seen/read. Scroll-to-read
    /// tracking only runs once this flips true.
    @State private var interactionReady = false

    /// First-unread unit of the chapter the book opened on, captured once so the
    /// reader resumes there without re-triggering when navigating chapters.
    private let initialResumeID: String?

    // MARK: Chapter pager (Snapchat-style interactive drag)
    /// Live horizontal drag translation of the chapter pager.
    @State private var dragOffset: CGFloat = 0
    /// Measured page width, used to drive snap animations from the arrows/menu.
    @State private var pageWidth: CGFloat = 0
    /// Far-left strip reserved for the system swipe-back (exit book) gesture, so a
    /// left-edge drag exits the book instead of changing chapter.
    private let edgeExitZone: CGFloat = 28
    /// How far you must drag (as a fraction of width) to commit a chapter change.
    private let swipeCommitFraction: CGFloat = 0.28

    init(book: Book) {
        let model = ReaderViewModel(book: book)
        _vm = State(wrappedValue: model)
        initialResumeID = model.resumeUnitID
    }

    var body: some View {
        ZStack(alignment: .top) {
            chapterPager
            topBar
        }
        .overlay(alignment: .bottom) { chapterNav }
        // Custom chrome over a fixed-inset page; system bars stay hidden so the
        // text never reflows.
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar, .tabBar)
        // Re-enable the system's interactive swipe-back (left edge → exit book).
        .background(InteractiveSwipeBack())
        .overlay(alignment: .top) {
            if vm.showPaceWarning {
                paceWarningCard
            } else if vm.unreadTextAbove {
                resumeChip
            }
        }
        .animation(OnboardingTheme.smooth, value: vm.showPaceWarning)
        .animation(OnboardingTheme.smooth, value: vm.unreadTextAbove)
        .sheet(isPresented: $showSummary) {
            BookSummarySheet(book: vm.book) { vm.restart() }
        }
        .confirmationDialog("Restart this book?", isPresented: $confirmRestart, titleVisibility: .visible) {
            Button("Restart book", role: .destructive) { vm.restart() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears your progress and the minutes earned from it, so you can read it again from the beginning.")
        }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            interactionReady = true
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 8) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text(vm.book.title)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            readerMenu
                .font(.title3)
                .frame(width: 40, height: 40)
                .contentShape(Rectangle())
        }
        .padding(.horizontal, 10)
        .frame(height: topBarHeight)
        .frame(maxWidth: .infinity)
        // Extend the bar under the status bar so scrolling text never shows above it.
        .background(.bar, ignoresSafeAreaEdges: .top)
    }

    private var readerMenu: some View {
        Menu {
            chapterMenu
            Divider()
            Button { showSummary = true } label: {
                Label("View summary", systemImage: "text.justify.left")
            }
            Button(role: .destructive) { confirmRestart = true } label: {
                Label("Restart book", systemImage: "arrow.counterclockwise")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
    }

    /// Top-bar submenu for jumping to any chapter.
    private var chapterMenu: some View {
        Menu {
            chapterPickerContent
        } label: {
            Label("Go to chapter", systemImage: "list.bullet")
        }
    }

    /// The chapter list itself, shared by the top `•••` submenu and the bottom-bar
    /// chapter button. Long books (e.g. the Bible) are bucketed into ranges so the
    /// menu stays navigable.
    @ViewBuilder
    private var chapterPickerContent: some View {
        let chapters = vm.book.chapters
        if chapters.count > 40 {
            let bucket = 25
            ForEach(Array(stride(from: 0, to: chapters.count, by: bucket)), id: \.self) { start in
                let end = min(start + bucket, chapters.count)
                Menu("Chapters \(start + 1)–\(end)") {
                    chapterButtons(start..<end)
                }
            }
        } else {
            chapterButtons(0..<chapters.count)
        }
    }

    @ViewBuilder
    private func chapterButtons(_ range: Range<Int>) -> some View {
        ForEach(range, id: \.self) { i in
            Button {
                jumpChapter(i)
            } label: {
                if i == vm.chapterIndex {
                    Label(vm.book.chapters[i].title, systemImage: "checkmark")
                } else {
                    Text(vm.book.chapters[i].title)
                }
            }
        }
    }

    // MARK: Chapter pager

    /// Three-page window (prev / current / next) offset by the live drag, so the
    /// current chapter follows the finger and the neighbour peeks in — a smooth,
    /// half-swipe-cancelable transition. Drag right (left→right) = previous
    /// chapter; drag left (right→left) = next chapter. The far-left edge is left to
    /// the system swipe-back so you can still swipe all the way from the left to
    /// exit the book.
    private var chapterPager: some View {
        GeometryReader { geo in
            let w = geo.size.width
            HStack(spacing: 0) {
                sidePage(prevIndex, width: w)
                chapterPage(vm.chapterIndex).frame(width: w)
                sidePage(nextIndex, width: w)
            }
            .offset(x: -w + dragOffset)
            .simultaneousGesture(pagerDrag(width: w))
            .onAppear { pageWidth = w }
            .onChange(of: w) { _, new in pageWidth = new }
        }
    }

    private var prevIndex: Int? { vm.canGoPrev ? vm.chapterIndex - 1 : nil }
    private var nextIndex: Int? { vm.canGoNext ? vm.chapterIndex + 1 : nil }

    @ViewBuilder
    private func sidePage(_ index: Int?, width: CGFloat) -> some View {
        if let index {
            chapterPage(index).frame(width: width)
        } else {
            Color.clear.frame(width: width)
        }
    }

    private func chapterPage(_ index: Int) -> some View {
        let chapter = vm.book.chapters[index]
        let active = index == vm.chapterIndex
        return ChapterTextView(
            units: chapter.units,
            title: chapter.title,
            bionic: bionicReading,
            isActive: active,
            interactionReady: interactionReady,
            topInset: topBarHeight,
            bottomInset: bottomBarHeight,
            resumeUnitID: active ? initialResumeID : nil,
            scrollTarget: active ? vm.pendingScrollTarget : nil,
            firstUnreadID: { vm.firstUnreadID },
            onVisible: { vm.unitBecameVisible($0) },
            onOffTop: { vm.unitScrolledOffTop($0) },
            onUnreadAbove: { vm.reportUnreadTextAbove($0) },
            onConsumedScrollTarget: { vm.consumeScrollTarget() }
        )
        .ignoresSafeArea()
        .id(index)
    }

    private func pagerDrag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard interactionReady else { return }
                // Reserve the left edge for the exit-book swipe.
                if value.startLocation.x < edgeExitZone { return }
                // Only horizontal-dominant drags page chapters; vertical scrolls
                // pass through to the page's own ScrollView.
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                var t = value.translation.width
                // Resist at the ends, where there's no neighbour to reveal.
                if (t > 0 && !vm.canGoPrev) || (t < 0 && !vm.canGoNext) { t *= 0.3 }
                dragOffset = t
            }
            .onEnded { value in
                guard interactionReady else { return }
                if value.startLocation.x < edgeExitZone { resetOffset(); return }
                guard abs(value.translation.width) > abs(value.translation.height) else {
                    resetOffset(); return
                }
                let t = value.translation.width
                let threshold = width * swipeCommitFraction
                if t <= -threshold, vm.canGoNext {
                    slide(forward: true, width: width)
                } else if t >= threshold, vm.canGoPrev {
                    slide(forward: false, width: width)
                } else {
                    resetOffset()
                }
            }
    }

    private func resetOffset() {
        withAnimation(.interactiveSpring(response: 0.3, dampingFraction: 0.86)) {
            dragOffset = 0
        }
    }

    /// Animate the pager fully to the neighbour, then swap the chapter and reset
    /// the offset in one non-animated transaction so the hand-off is seamless.
    private func slide(forward: Bool, width: CGFloat) {
        let target = forward ? -width : width
        withAnimation(.easeOut(duration: 0.22)) {
            dragOffset = target
        } completion: {
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                if forward { vm.goNextChapter() } else { vm.goPrevChapter() }
                dragOffset = 0
            }
        }
    }

    /// Adjacent navigation from the bottom arrows, animated like a swipe.
    private func slideChapter(forward: Bool) {
        guard forward ? vm.canGoNext : vm.canGoPrev else { return }
        if pageWidth > 0 {
            slide(forward: forward, width: pageWidth)
        } else {
            if forward { vm.goNextChapter() } else { vm.goPrevChapter() }
        }
    }

    /// Direct jump from the chapter menu (no slide-through for distant chapters).
    private func jumpChapter(_ i: Int) {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            vm.goToChapter(i)
            dragOffset = 0
        }
    }

    // MARK: Bottom bar

    private var chapterNav: some View {
        VStack(spacing: 0) {
            // Slim chapter reading-progress bar (replaces the in-text highlight).
            ChapterProgressBar(progress: vm.chapterProgress)
            HStack(spacing: 8) {
                chapterArrow("chevron.left", enabled: vm.canGoPrev) { slideChapter(forward: false) }
                Spacer(minLength: 0)
                VStack(spacing: 3) {
                    BalancePill(text: vm.balanceText)
                    Menu {
                        chapterPickerContent
                    } label: {
                        HStack(spacing: 3) {
                            Text("Chapter \(vm.chapterIndex + 1) of \(vm.book.chapters.count)")
                            Image(systemName: "chevron.up.chevron.down").font(.system(size: 9))
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
                chapterArrow("chevron.right", enabled: vm.canGoNext) { slideChapter(forward: true) }
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 2)
        }
        // Extend the bar under the home indicator so scrolling text stays covered.
        .background(.bar, ignoresSafeAreaEdges: .bottom)
    }

    private func chapterArrow(_ systemName: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title3.weight(.semibold))
                .frame(width: 88, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? OnboardingTheme.accent : Color.secondary)
        .disabled(!enabled)
    }

    /// Non-blocking card shown while the pace guard is rejecting credits: the
    /// user scrolled text off screen faster than a human could read it. Offers
    /// a one-tap jump back to the first uncounted passage; auto-dismisses
    /// after a quiet period.
    private var paceWarningCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "hare.fill")
                    .foregroundStyle(OnboardingTheme.accent)
                Text("Too fast to count")
                    .font(.headline)
            }
            Text("You scrolled past text faster than anyone can read, so it didn't bank minutes. Unhighlighted passages haven't counted yet.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 8) {
                Button {
                    vm.jumpToFirstUnread()
                } label: {
                    Text("Back to where I left off")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(OnboardingTheme.accent)
                Button("Keep going") { vm.dismissPaceWarning() }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(OnboardingTheme.accent.opacity(0.35)))
        .padding(.horizontal, 24)
        .padding(.top, topBarHeight + 10)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    /// Floating chip shown whenever uncounted text sits above the viewport
    /// (e.g. after dismissing the card, or after deliberately flinging ahead).
    /// Tapping jumps back to the first unread passage.
    private var resumeChip: some View {
        Button {
            vm.jumpToFirstUnread()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up")
                Text("Uncounted text above")
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(OnboardingTheme.accent)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(.regularMaterial))
            .overlay(Capsule().strokeBorder(OnboardingTheme.accent.opacity(0.35)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .padding(.top, topBarHeight + 8)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

private struct UnitView: View {
    let unit: ReadingUnit
    let read: Bool
    let bionic: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let label = unit.label {
                Text(label).font(.caption2.weight(.bold))
                    .foregroundStyle(OnboardingTheme.accent).baselineOffset(2)
            }
            unitText
                .font(.system(.body, design: .serif))
                .multilineTextAlignment(.leading)
                .foregroundStyle(read ? OnboardingTheme.accent : Color.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6).padding(.horizontal, 8)
        .animation(OnboardingTheme.smooth, value: read)
    }

    @ViewBuilder
    private var unitText: some View {
        if bionic {
            Text(BionicText.attributed(
                unit.text,
                boldFont: BionicText.boldFont(textStyle: .body)))
        } else {
            Text(unit.text)
        }
    }
}

/// A slim, unobtrusive chapter reading-progress indicator. Fills left→right as
/// units in the current chapter are read (credited).
private struct ChapterProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.secondary.opacity(0.18))
                Rectangle().fill(OnboardingTheme.accent)
                    .frame(width: geo.size.width * max(0, min(1, progress)))
            }
        }
        .frame(height: 3)
        .animation(OnboardingTheme.smooth, value: progress)
    }
}

/// Re-enables UIKit's interactive pop (edge swipe-back) for a pushed screen whose
/// navigation back button is hidden. Gives the smooth, half-swipe-cancelable
/// "drag from the left edge to go back" gesture for free.
private struct InteractiveSwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Enabler { Enabler() }
    func updateUIViewController(_ uiViewController: Enabler, context: Context) {}

    final class Enabler: UIViewController, UIGestureRecognizerDelegate {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            guard let pop = navigationController?.interactivePopGestureRecognizer else { return }
            pop.isEnabled = true
            pop.delegate = self
        }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
        // Let the edge-pan begin alongside the page's own scroll/drag gestures.
        func gestureRecognizer(_ g: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
