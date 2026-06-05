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

    /// Briefly false right after the view appears so the tap that navigated into
    /// the reader can't leak through and mark a unit read.
    @State private var interactionReady = false

    /// One-shot: on the first appearance of the resumed chapter, scroll to where
    /// the user left off. Chapter changes after that start at the top.
    @State private var didInitialScroll = false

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
        _vm = State(wrappedValue: ReaderViewModel(book: book))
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
        .overlay {
            if vm.showComprehensionPrompt { comprehensionOverlay }
        }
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
        .background(.bar)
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
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(chapter.title)
                        .font(.system(.title2, design: .serif).weight(.bold))
                        .padding(.top, 8)
                    ForEach(chapter.units) { unit in
                        UnitView(unit: unit, read: vm.isRead(unit),
                                 bionic: bionicReading) {
                            // Only the centered (current) chapter is tappable.
                            guard interactionReady, index == vm.chapterIndex else { return }
                            vm.tapUnit(unit)
                        }
                        .id(unit.id)
                    }
                }
                .padding(.horizontal, 20)
                // Constant insets reserve room for the bars so the page sits clear
                // of them.
                .padding(.top, topBarHeight + 8)
                .padding(.bottom, bottomBarHeight + 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .onAppear { resumeIfNeeded(index: index, proxy: proxy) }
        }
        .id(index)
    }

    /// On first showing the resumed chapter, jump (without animation) to the unit
    /// the reader left off at, placing it just below the top bar.
    private func resumeIfNeeded(index: Int, proxy: ScrollViewProxy) {
        guard index == vm.chapterIndex, !didInitialScroll else { return }
        didInitialScroll = true
        guard let anchor = vm.resumeUnitID else { return }
        DispatchQueue.main.async {
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                proxy.scrollTo(anchor, anchor: UnitPoint(x: 0.5, y: 0.12))
            }
        }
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
        .background(.bar)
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

    private var comprehensionOverlay: some View {
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.bubble.fill")
                    .font(.largeTitle).foregroundStyle(OnboardingTheme.accent)
                Text("Slow down").font(.title2.bold())
                Text("Are you actually reading this? Earning is paused for a moment.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                Button("Got it") { vm.dismissComprehensionPrompt() }
                    .buttonStyle(.borderedProminent)
            }
            .padding(28)
            .background(RoundedRectangle(cornerRadius: 20).fill(Color(.systemBackground)))
            .padding(40)
        }
        .transition(.opacity)
    }
}

private struct UnitView: View {
    let unit: ReadingUnit
    let read: Bool
    let bionic: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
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
        }
        .buttonStyle(.plain)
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
