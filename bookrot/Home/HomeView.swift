import SwiftUI
import Charts
import BookrotKit

struct HomeView: View {
    @State private var vm = HomeViewModel()
    let openRead: () -> Void
    let openSettings: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    topBar
                    greetingBlock
                    if AppConfig.screenTimeAvailable {
                        UnlockCard(openRead: openRead, openSettings: openSettings)
                    }
                    streakCard
                    passageCard
                    continueReading
                    weeklyCard
                    journeyCard
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { vm.reload() }
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            circleIcon("bookmark.fill", action: openRead)
            Spacer()
            BalancePill(text: vm.balanceText)
            circleIcon("gearshape.fill", action: openSettings)
        }
        .padding(.top, 8)
    }

    private func circleIcon(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OnboardingTheme.accent)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
        }
        .buttonStyle(.plain)
    }

    // MARK: Greeting

    private var greetingBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(vm.greeting)
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(vm.name)
                .font(.system(size: 34, design: .serif).weight(.bold))
            Text(vm.dateText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.top, 2)
        }
    }

    // MARK: Streak

    private var streakCard: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(vm.streak > 0 ? AnyShapeStyle(flameGradient)
                                        : AnyShapeStyle(Color(.systemGray5)))
                    .frame(width: 56, height: 56)
                Image(systemName: "flame.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(vm.streak > 0 ? .white : Color.secondary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.streak == 0
                     ? "No streak yet"
                     : "\(vm.streak) day\(vm.streak == 1 ? "" : "s")")
                    .font(.title2.weight(.bold))
                    .contentTransition(.numericText(value: Double(vm.streak)))
                Text(streakSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            weekDots
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(card)
    }

    private var streakSubtitle: String {
        if vm.streak == 0 { return "Read today to start a streak" }
        if vm.readToday { return "Read today — keep it going!" }
        return "Read today to keep your streak"
    }

    private var weekDots: some View {
        HStack(spacing: 7) {
            ForEach(vm.week) { day in
                VStack(spacing: 4) {
                    Circle()
                        .fill(day.units > 0 ? AnyShapeStyle(flameGradient)
                                            : AnyShapeStyle(Color(.systemGray5)))
                        .frame(width: 9, height: 9)
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    private var flameGradient: LinearGradient {
        LinearGradient(colors: [Color.orange, Color(red: 0.93, green: 0.26, blue: 0.21)],
                       startPoint: .top, endPoint: .bottom)
    }

    // MARK: Passage of the day

    private var passageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("EXCERPT OF THE DAY", systemImage: "text.quote")
            Text(vm.passageText.isEmpty ? "Read an excerpt to start earning screen time." : vm.passageText)
                .font(.system(.title3, design: .serif))
                .fixedSize(horizontal: false, vertical: true)
            if !vm.passageSource.isEmpty {
                Text(vm.passageSource)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(OnboardingTheme.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(card)
    }

    // MARK: Continue reading

    @ViewBuilder
    private var continueReading: some View {
        if !vm.books.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                sectionLabel("CONTINUE READING", systemImage: "books.vertical.fill")
                ForEach(vm.books) { item in
                    NavigationLink {
                        if let book = LibraryLoader.loadBook(id: item.id) {
                            ReaderView(book: book)
                        }
                    } label: {
                        bookRow(item)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func bookRow(_ item: HomeViewModel.BookProgress) -> some View {
        HStack(spacing: 14) {
            BookCover(coverImageName: item.entry.coverImageName, title: item.entry.title,
                      width: 46, height: 64, corner: 8)
            VStack(alignment: .leading, spacing: 6) {
                Text(item.entry.title)
                    .font(.headline)
                    .lineLimit(1)
                Text(item.entry.author)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ProgressView(value: item.fraction)
                    .tint(OnboardingTheme.accent)
                    .padding(.top, 2)
                Text("\(item.percent)% · \(item.readUnits)/\(item.total) units")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(card)
    }

    // MARK: Weekly chart

    private var weeklyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                sectionLabel("THIS WEEK", systemImage: "calendar")
                Spacer()
                Text("units per day").font(.caption).foregroundStyle(.secondary)
            }
            Chart(vm.week) { day in
                BarMark(
                    x: .value("Day", day.date, unit: .day),
                    y: .value("Units", day.units),
                    width: .fixed(20)
                )
                .foregroundStyle(OnboardingTheme.brandGradient)
                .clipShape(Capsule())
                .annotation(position: .top) {
                    if day.units > 0 {
                        Text("\(day.units)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: vm.week.map(\.date)) { value in
                    AxisValueLabel(format: .dateTime.weekday(.narrow))
                        .font(.caption2)
                }
            }
            .frame(height: 150)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(card)
    }

    // MARK: Journey ring

    private var journeyCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionLabel("READING JOURNEY", systemImage: "flag.checkered")
            HStack(spacing: 20) {
                ZStack {
                    Circle().stroke(Color(.systemGray5), lineWidth: 12)
                    Circle()
                        .trim(from: 0, to: vm.journeyFraction)
                        .stroke(OnboardingTheme.brandGradient,
                                style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(vm.journeyPercent)%")
                        .font(.title2.weight(.bold).monospacedDigit())
                }
                .frame(width: 110, height: 110)

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(vm.totalUnitsRead)")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(OnboardingTheme.brandGradient)
                        .contentTransition(.numericText(value: Double(vm.totalUnitsRead)))
                    Text("units read")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Label("\(vm.balanceText) earned", systemImage: "clock.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(OnboardingTheme.accent)
                        .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(card)
    }

    // MARK: Helpers

    private func sectionLabel(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.bold))
            .foregroundStyle(.secondary)
            .labelStyle(.titleAndIcon)
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground))
    }
}

#Preview {
    HomeView(openRead: {}, openSettings: {})
}
