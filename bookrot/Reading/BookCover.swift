import SwiftUI
import BookrotKit

/// A book's cover artwork. Renders the bundled cover image when one was fetched
/// at ingest, otherwise a styled gradient placeholder (e.g. for the Bible).
struct BookCover: View {
    let coverImageName: String?
    let title: String
    var width: CGFloat
    var height: CGFloat
    var corner: CGFloat = 10

    var body: some View {
        Group {
            if let image = BookCoverCache.image(named: coverImageName) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                placeholder
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(Color.black.opacity(0.08))
        )
        .shadow(color: .black.opacity(0.12), radius: 4, x: 0, y: 2)
    }

    private var placeholder: some View {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(OnboardingTheme.brandGradient)
            .overlay(
                VStack(spacing: 6) {
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: width * 0.28, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(title)
                        .font(.system(size: max(8, width * 0.13), weight: .semibold, design: .serif))
                        .foregroundStyle(.white.opacity(0.95))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.6)
                }
                .padding(width * 0.12)
            )
    }
}

/// Tiny in-memory cache so cover JPEGs are decoded once per session.
enum BookCoverCache {
    private static var cache: [String: UIImage] = [:]

    static func image(named name: String?) -> UIImage? {
        guard let name else { return nil }
        if let cached = cache[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg"),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else { return nil }
        cache[name] = image
        return image
    }
}
