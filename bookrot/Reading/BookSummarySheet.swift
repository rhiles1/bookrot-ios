import SwiftUI
import BookrotKit

/// Lightweight "About this book" sheet shown from the reader's menu. Lets the
/// reader revisit the cover/summary mid-book and offers a guarded restart.
struct BookSummarySheet: View {
    let book: Book
    /// Called when the user confirms a restart (parent performs the reset).
    let onRestart: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var confirmRestart = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    BookCover(coverImageName: book.coverImageName, title: book.title,
                              width: 130, height: 190, corner: 12)
                        .padding(.top, 8)

                    VStack(spacing: 4) {
                        Text(book.title)
                            .font(.system(.title2, design: .serif).weight(.bold))
                            .multilineTextAlignment(.center)
                        Text(book.author)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    if let summary = book.summary, !summary.isEmpty {
                        Text(summary)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button(role: .destructive) {
                        confirmRestart = true
                    } label: {
                        Label("Restart book", systemImage: "arrow.counterclockwise")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Restart this book?", isPresented: $confirmRestart, titleVisibility: .visible) {
                Button("Restart book", role: .destructive) {
                    onRestart()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears your progress and the minutes earned from it, so you can read it again from the beginning.")
            }
        }
    }
}
