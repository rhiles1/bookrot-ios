import SwiftUI
import BookrotKit

struct LibraryView: View {
    @State private var rows: [Row] = []
    @State private var balanceText: String = LedgerState.minutesText(0)
    @State private var query: String = ""

    /// A library entry plus its progress, used for display and sorting.
    struct Row: Identifiable {
        let entry: LibraryEntry
        let readUnits: Int
        let lastReadAt: Date?
        var id: String { entry.id }
        var total: Int { entry.totalUnits }
        var fraction: Double { total > 0 ? min(1, Double(readUnits) / Double(total)) : 0 }
        var percent: Int { Int((fraction * 100).rounded()) }
        var started: Bool { readUnits > 0 }
    }

    /// Rows filtered by the current search query (title or author). Sorting from
    /// `reload()` is preserved.
    private var filteredRows: [Row] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return rows }
        return rows.filter {
            $0.entry.title.localizedCaseInsensitiveContains(q)
                || $0.entry.author.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if filteredRows.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    ForEach(filteredRows) { row in
                        NavigationLink(value: row.id) {
                            rowView(row)
                        }
                    }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search by title or author")
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { BalancePill(text: balanceText) }
                    .hideSharedBackgroundIfAvailable()
            }
            .navigationDestination(for: String.self) { bookID in
                // Load full content lazily only when a book is opened.
                if let row = rows.first(where: { $0.id == bookID }),
                   let book = LibraryLoader.loadBook(id: bookID) {
                    // Already reading → straight into the reader (no summary detour).
                    // Not yet started → show the preview/summary first.
                    if row.started {
                        ReaderView(book: book)
                    } else {
                        BookDetailView(book: book)
                    }
                }
            }
            .onAppear(perform: reload)
        }
    }

    private func rowView(_ row: Row) -> some View {
        HStack(spacing: 14) {
            BookCover(coverImageName: row.entry.coverImageName, title: row.entry.title,
                      width: 50, height: 72, corner: 8)
            VStack(alignment: .leading, spacing: 4) {
                Text(row.entry.title).font(.headline).lineLimit(2)
                Text(row.entry.author).font(.subheadline).foregroundStyle(.secondary)
                if row.started {
                    ProgressView(value: row.fraction)
                        .tint(OnboardingTheme.accent)
                        .padding(.top, 2)
                    Text("\(row.percent)% · \(row.readUnits)/\(row.total) units")
                        .font(.caption2).foregroundStyle(.secondary)
                } else {
                    Text("\(row.total) units").font(.caption).foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func reload() {
        let library = LibraryLoader.entries()
        let mapped = library.map { entry -> Row in
            let p = ReadingProgressStore.load(bookID: entry.id)
            return Row(entry: entry, readUnits: p.readUnitIDs.count, lastReadAt: p.lastReadAt)
        }
        // Most recently read first; unread books keep their catalog order after.
        rows = mapped.enumerated().sorted { lhs, rhs in
            switch (lhs.element.lastReadAt, rhs.element.lastReadAt) {
            case let (l?, r?): return l > r
            case (.some, .none): return true
            case (.none, .some): return false
            case (.none, .none): return lhs.offset < rhs.offset
            }
        }.map(\.element)

        balanceText = LedgerController().state.balanceMinutesText
    }
}

#Preview {
    LibraryView()
}
