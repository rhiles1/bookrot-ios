import SwiftUI
import BookrotKit

struct ReaderView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var vm: ReaderViewModel
    @AppStorage("settings.bionicReading") private var bionicReading = false
    @State private var showSummary = false
    @State private var confirmRestart = false

    /// Constant insets reserved for the floating chrome so the page text never
    /// shifts when the bars fade in/out.
    private let topBarHeight: CGFloat = 50
    private let bottomBarHeight: CGFloat = 64
    /// Immersive mode: hide the nav bar, tab bar, and bottom reader bar so the
    /// page fills the screen. Tap the page or the right margin to bring chrome back.
    @State private var chromeHidden = false
    /// Briefly false right after the view appears so the tap that navigated into
    /// the reader can't leak through and toggle chrome / mark a unit read.
    @State private var interactionReady = false

    // Auto-immersion: once the reader is calm (no scrolling for a beat) the chrome
    // fades away. Scrolling no longer forces it back — tap to do that.
    @State private var calmTask: Task<Void, Never>?
    /// After chrome is revealed, hold off auto-immersion so it doesn't snap shut.
    @State private var autoImmersePausedUntil = Date.distantPast

    /// Width of the invisible right-edge tap zone for toggling immersion. The text
    /// column is unchanged; this only overlaps the right margin/edge of the text.
    private let immersionTapZoneWidth: CGFloat = 44

    init(book: Book) {
        _vm = State(wrappedValue: ReaderViewModel(book: book))
    }

    var body: some View {
        ZStack(alignment: .top) {
            chapterScroll
            topBar
                .offset(y: chromeHidden ? -(topBarHeight + 12) : 0)
                .opacity(chromeHidden ? 0 : 1)
                .allowsHitTesting(!chromeHidden)
        }
        .overlay(alignment: .bottom) {
            chapterNav
                .offset(y: chromeHidden ? (bottomBarHeight + 12) : 0)
                .opacity(chromeHidden ? 0 : 1)
                .allowsHitTesting(!chromeHidden)
        }
        // Custom chrome floats over a fixed-inset page, so the system bars never
        // reflow the text. They stay hidden for the whole reader session.
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar, .tabBar)
        // Re-enable the system's interactive swipe-back (left edge → exit book)
        // even though the back button is hidden. Smooth, half-swipe cancelable.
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
            scheduleImmerse(after: 1.5)
        }
        .onDisappear { calmTask?.cancel() }
        // Failsafe: re-tapping the same sentence (e.g. trying to escape) toggles
        // immersion so the chrome — and the back button — come back.
        .onChange(of: vm.immersionToggleRequests) { _, _ in toggleChrome() }
        // Runs alongside the ScrollView so we can read drag velocity without
        // stealing the scroll.
        .simultaneousGesture(immersionDrag)
    }

    private var immersionDrag: some Gesture {
        DragGesture(minimumDistance: 10)
            .onEnded { _ in
                guard interactionReady else { return }
                // Calm scrolling settles back into immersion. Fast flicks no longer
                // pop the chrome — tap the page or the right margin for that.
                scheduleImmerse(after: 0.8)
            }
    }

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
                withAnimation(OnboardingTheme.smooth) { vm.goToChapter(i) }
            } label: {
                if i == vm.chapterIndex {
                    Label(vm.book.chapters[i].title, systemImage: "checkmark")
                } else {
                    Text(vm.book.chapters[i].title)
                }
            }
        }
    }

    private var chapterScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(vm.chapter.title)
                    .font(.system(.title2, design: .serif).weight(.bold))
                    .padding(.top, 8)
                ForEach(vm.chapter.units) { unit in
                    UnitView(unit: unit, read: vm.isRead(unit),
                             bionic: bionicReading) {
                        guard interactionReady else { return }
                        vm.tapUnit(unit)
                    }
                }
            }
            .padding(.horizontal, 20)
            // Constant insets reserve room for the floating bars so the page
            // sits in the same place whether or not the chrome is showing, and
            // the bars never cover the first/last lines.
            .padding(.top, topBarHeight + 8)
            .padding(.bottom, bottomBarHeight + 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { toggleChrome() }
        }
        .overlay(alignment: .trailing) {
            // Wider invisible safe zone along the right edge: tapping here always
            // toggles immersion, even over the right edge of a line of text. The
            // text column itself is unchanged — only this tap zone is wider.
            Color.clear
                .frame(width: immersionTapZoneWidth)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { toggleChrome() }
        }
        .id(vm.chapterIndex)
        .transition(.opacity)
    }

    // MARK: Immersion control

    /// Manual toggle (tap on whitespace, or the same-sentence failsafe).
    private func toggleChrome() {
        guard interactionReady else { return }
        if chromeHidden { revealChrome(pause: 6) } else { setChrome(true) }
    }

    private func setChrome(_ hidden: Bool) {
        guard chromeHidden != hidden else { return }
        withAnimation(OnboardingTheme.smooth) { chromeHidden = hidden }
    }

    /// Bring chrome back and hold off auto-immersion for `pause` seconds so it
    /// doesn't immediately snap shut while the user looks for the exit.
    private func revealChrome(pause: Double) {
        autoImmersePausedUntil = Date().addingTimeInterval(pause)
        setChrome(false)
        scheduleImmerse(after: pause + 0.1)
    }

    /// Fade chrome away for immersion once `seconds` of calm have passed (never
    /// before any active auto-immersion pause expires).
    private func scheduleImmerse(after seconds: Double) {
        calmTask?.cancel()
        calmTask = Task { @MainActor in
            let target = max(Date().addingTimeInterval(seconds), autoImmersePausedUntil)
            let delay = target.timeIntervalSinceNow
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled, interactionReady, !chromeHidden else { return }
            setChrome(true)
        }
    }

    private var chapterNav: some View {
        HStack(spacing: 8) {
            chapterArrow("chevron.left", enabled: vm.canGoPrev) { vm.goPrevChapter() }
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
            chapterArrow("chevron.right", enabled: vm.canGoNext) { vm.goNextChapter() }
        }
        .padding(.horizontal, 8)
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background(.bar)
    }

    private func chapterArrow(_ systemName: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(OnboardingTheme.smooth) { action() }
        } label: {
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
