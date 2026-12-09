import SwiftUI

struct BookCover: View {
    let book: Book
    let image: NSImage?
    let theme: BookTheme
    let remove: () -> Void
    @State private var hovered = false
    static let size = CGSize(width: 114, height: 166)

    private var isReading: Bool {
        book.openedAt != nil && book.currentPage < book.pages - 1 && book.progress > 0
    }

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: theme.spineRadius,
            bottomLeadingRadius: theme.spineRadius,
            bottomTrailingRadius: theme.cornerRadius,
            topTrailingRadius: theme.cornerRadius
        )
        let edgeShape = UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: theme.brutal ? 0 : 4,
            topTrailingRadius: theme.brutal ? 0 : 4
        )
        ZStack(alignment: .bottomLeading) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let image {
                        Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        generated
                    }
                }
                .frame(width: Self.size.width, height: Self.size.height)
                .clipShape(shape)
                .overlay(alignment: .leading) {
                    LinearGradient(colors: [.black.opacity(0.26), .white.opacity(0.14), .black.opacity(0.05), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: 11)
                }
                .overlay(alignment: .trailing) {
                    Rectangle()
                        .fill(LinearGradient(colors: [.clear, .black.opacity(0.08)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 3)
                }
                .overlay(shape.strokeBorder(theme.borderColor, lineWidth: theme.borderWidth))

                if isReading {
                    BookmarkFlag(color: theme.accent)
                        .offset(x: -12, y: -3)
                }
            }
            .overlay(alignment: .topLeading) {
                if hovered {
                    Button(action: remove) {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 16)).foregroundStyle(.white, .black.opacity(0.5))
                    }
                    .buttonStyle(.plain).padding(6).help("从书房移除")
                }
            }
            .background(alignment: .trailing) {
                edgeShape
                    .fill(Color(nsColor: theme.pageEdge))
                    .overlay {
                        if theme.brutal {
                            edgeShape.strokeBorder(theme.borderColor, lineWidth: 1)
                        }
                    }
                    .frame(width: 6, height: Self.size.height - 4)
                    .offset(x: 3, y: 1)
            }
            .shadow(
                color: theme.brutal
                    ? theme.ink.opacity(hovered ? 0.62 : 0.48)
                    : .black.opacity(hovered ? 0.30 : 0.20),
                radius: theme.brutal ? 0 : (hovered ? 8 : 4),
                x: theme.brutal ? (hovered ? 4 : 3) : 2,
                y: theme.brutal ? (hovered ? 6 : 3) : (hovered ? 7 : 3)
            )
            .offset(y: hovered ? -5 : 0)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .bottomLeading)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.26, dampingFraction: 0.74), value: hovered)
    }

    private var generated: some View {
        ZStack {
            BookTheme.coverColor(book.title)
            LinearGradient(colors: [.white.opacity(0.10), .clear, .black.opacity(0.18)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 10) {
                Rectangle().fill(.white.opacity(0.55)).frame(width: 40, height: theme.brutal ? 1.5 : 1)
                Text(book.title).font(.system(size: 14, weight: theme.titleWeight, design: theme.titleDesign)).multilineTextAlignment(.center)
                    .lineLimit(4).minimumScaleFactor(0.7)
                if let author = book.author {
                    Text(author).font(.system(size: 10, design: theme.bodyDesign)).opacity(0.82).lineLimit(1)
                }
                Rectangle().fill(.white.opacity(0.55)).frame(width: 40, height: theme.brutal ? 1.5 : 1)
            }
            .foregroundStyle(.white).padding(.horizontal, 14)
        }
    }
}

private struct BookmarkFlag: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: size.width, y: 0))
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: size.width / 2, y: size.height - 4))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()
            context.fill(path, with: .color(color))
        }
        .frame(width: 8, height: 18)
        .shadow(color: .black.opacity(0.22), radius: 1, y: 1)
    }
}
