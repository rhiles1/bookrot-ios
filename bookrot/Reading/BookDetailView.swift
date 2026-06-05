import SwiftUI
import BookrotKit

/// Preview screen for a book: cover, summary, progress, and a button into the
/// reader. Pushed from the Library when a book is tapped.
struct BookDetailView: View {
    let book: Book

    @State private var progress = ReadingProgress()

    private var readUnits: Int { progress.readUnitIDs.count }
    private var total: Int { book.totalUnits }
    private var fraction: Double { total > 0 ? min(1, Double(readUnits) / Double(total)) : 0 }
    private var percent: Int { Int((fraction * 100).rounded()) }
    private var started: Bool { progress.hasStarted }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                BookCover(coverImageName: book.coverImageName, title: book.title,
                          width: 170, height: 250, corner: 14)
                    .padding(.top, 8)

                VStack(spacing: 6) {
                    Text(book.title)
                        .font(.system(.title, design: .serif).weight(.bold))
                        .multilineTextAlignment(.center)
                    Text(book.author)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                metaRow

                if started {
                    progressCard
                }

                if let summary = book.summary, !summary.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ABOUT")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                        Text(summary)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                readButton
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { progress = ReadingProgressStore.load(bookID: book.id) }
    }

    private var metaRow: some View {
        HStack(spacing: 24) {
            stat("\(book.chapters.count)", "chapters")
            stat("\(total)", "units")
            if started { stat("\(percent)%", "read") }
        }
        .frame(maxWidth: .infinity)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.weight(.bold).monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: fraction).tint(OnboardingTheme.accent)
            Text("\(readUnits) of \(total) units read")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground)))
    }

    private var readButton: some View {
        NavigationLink {
            ReaderView(book: book)
        } label: {
            Text(started ? "Continue reading" : "Start reading")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(OnboardingTheme.brandGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }
}
