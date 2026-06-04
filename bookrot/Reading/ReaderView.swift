import SwiftUI
import BookrotKit

struct ReaderView: View {
    @State private var vm: ReaderViewModel
    @AppStorage("settings.bionicReading") private var bionicReading = false
    @AppStorage("settings.bionicStrength") private var bionicStrength = 0.6
    @State private var showSummary = false
    @State private var confirmRestart = false
    /// Immersive mode: hide the nav bar, tab bar, and bottom reader bar so the
    /// page fills the screen. Tap the page (or swipe down) to bring chrome back.
    @State private var chromeHidden = false
    /// Briefly false right after the view appears so the tap that navigated into
    /// the reader can't leak through and toggle chrome / mark a unit read.
    @State private var interactionReady = false

    // Auto-immersion: derive scroll velocity from the content offset to decide
    // when to fade chrome away (calm reading) or bring it back (fast scrolling).
    @State private var lastOffset: CGFloat = 0
    @State private var lastOffsetTime = Date()
    @State private var calmTask: Task<Void, Never>?
    /// Ignore offset changes briefly after a chrome toggle (layout shift would
    /// otherwise read as a huge "scroll").
    @State private var suppressScrollUntil = Date.distantPast
    /// After the user explicitly reveals chrome, hold off auto-immersion so it
    /// doesn't immediately re-hide on them.
    @State private var autoImmersePausedUntil = Date.distantPast

    /// Points/second above which a scroll counts as a "fast flick" → exit
    /// immersion. Tunable; reading scrolls sit well below this.
    private let fastScrollThreshold: CGFloat = 1400

    init(book: Book) {
        _vm = State(wrappedValue: ReaderViewModel(book: book))
    }

    var body: some View {
        VStack(spacing: 0) {
            chapterScroll
        }
        .navigationTitle(vm.book.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(chromeHidden ? .hidden : .visible, for: .navigationBar, .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { readerMenu }
        }
        .statusBarHidden(chromeHidden)
        .safeAreaInset(edge: .bottom) {
            if !chromeHidden { chapterNav }
        }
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
            scheduleCalmImmersion()
        }
        .onDisappear { calmTask?.cancel() }
        // Failsafe: tapping the same sentence repeatedly (e.g. trying to escape)
        // toggles immersion so the chrome — and the back button — come back.
        .onChange(of: vm.immersionToggleRequests) { _, _ in toggleChrome() }
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    if abs(dx) > abs(dy) {
                        // Mostly-horizontal: chapter navigation.
                        if dx > 40 {
                            withAnimation(OnboardingTheme.smooth) { vm.goNextChapter() }
                        } else if dx < -40 {
                            withAnimation(OnboardingTheme.smooth) { vm.goPrevChapter() }
                        }
                    } else if dy > 50, chromeHidden {
                        // Swipe down while immersed → bring the chrome back.
                        setChrome(false, userInitiated: true)
                    }
                }
        )
    }

    private var readerMenu: some View {
        Menu {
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

    private var chapterScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(vm.chapter.title)
                    .font(.system(.title2, design: .serif).weight(.bold))
                    .padding(.top, 8)
                ForEach(vm.chapter.units) { unit in
                    UnitView(unit: unit, read: vm.isRead(unit),
                             bionic: bionicReading, bionicStrength: bionicStrength) {
                        guard interactionReady else { return }
                        vm.tapUnit(unit)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, chromeHidden ? 12 : 0)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { toggleChrome() }
            .background(
                GeometryReader { geo in
                    Color.clear.preference(
                        key: ScrollOffsetKey.self,
                        value: geo.frame(in: .named("readerScroll")).minY)
                }
            )
        }
        .coordinateSpace(name: "readerScroll")
        .onPreferenceChange(ScrollOffsetKey.self) { handleScroll($0) }
        .id(vm.chapterIndex)
        .transition(.opacity)
    }

    // MARK: Immersion control

    private func toggleChrome() {
        guard interactionReady else { return }
        setChrome(!chromeHidden, userInitiated: true)
    }

    /// Single entry point for changing chrome visibility. Suppresses the scroll
    /// reading caused by the resulting layout shift, and (when the user reveals
    /// chrome) pauses auto-immersion so it doesn't snap shut again.
    private func setChrome(_ hidden: Bool, userInitiated: Bool) {
        guard chromeHidden != hidden else { return }
        suppressScrollUntil = Date().addingTimeInterval(0.45)
        if userInitiated && !hidden {
            autoImmersePausedUntil = Date().addingTimeInterval(6)
        }
        withAnimation(OnboardingTheme.smooth) { chromeHidden = hidden }
    }

    private func handleScroll(_ offset: CGFloat) {
        let now = Date()
        defer { lastOffset = offset; lastOffsetTime = now }
        guard interactionReady, now >= suppressScrollUntil else { return }
        let dt = now.timeIntervalSince(lastOffsetTime)
        guard dt > 0.001 else { return }
        let velocity = abs(offset - lastOffset) / CGFloat(dt)   // points/second
        if velocity > fastScrollThreshold, chromeHidden {
            // Rapid flick → user wants out of immersion.
            setChrome(false, userInitiated: false)
        }
        scheduleCalmImmersion()
    }

    /// After a beat of calm (no fast scrolling), fade chrome away for immersion.
    private func scheduleCalmImmersion() {
        calmTask?.cancel()
        calmTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled, interactionReady else { return }
            guard Date() >= autoImmersePausedUntil else { return }
            if !chromeHidden { setChrome(true, userInitiated: false) }
        }
    }

    private var chapterNav: some View {
        HStack(spacing: 8) {
            chapterArrow("chevron.left", enabled: vm.canGoPrev) { vm.goPrevChapter() }
            Spacer(minLength: 0)
            VStack(spacing: 3) {
                BalancePill(text: vm.balanceText)
                Text("Chapter \(vm.chapterIndex + 1) of \(vm.book.chapters.count)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            chapterArrow("chevron.right", enabled: vm.canGoNext) { vm.goNextChapter() }
        }
        .padding(.horizontal, 8)
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background(.bar)
        .transition(.move(edge: .bottom).combined(with: .opacity))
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
    let bionicStrength: Double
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
                ratio: BionicText.ratio(forStrength: bionicStrength),
                boldFont: .system(.body, design: .serif,
                                  weight: BionicText.weight(forStrength: bionicStrength))))
        } else {
            Text(unit.text)
        }
    }
}

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
