import SwiftUI
import FeatureKit

struct ShelfView: View {
    let store: BookStore
    let theme: BookTheme
    let open: (Book) -> Void
    @State private var removing: Book?
    @State private var targeted = false

    private static let gap: CGFloat = 34
    private static let inset: CGFloat = 48
    private static let rowInset: CGFloat = 16

    var body: some View {
        VStack(spacing: 0) {
            header
            if store.shelf.books.isEmpty {
                emptyShelf
            } else {
                GeometryReader { geo in
                    ScrollView {
                        VStack(spacing: 30) {
                            ForEach(Array(rows(width: geo.size.width).enumerated()), id: \.offset) { _, row in
                                shelfRow(row)
                            }
                        }
                        .padding(.horizontal, Self.inset).padding(.vertical, 28)
                    }
                }
            }
        }
        .background {
            ZStack {
                theme.wall
                if !theme.brutal {
                    RadialGradient(colors: [Color(nsColor: theme.deskGlow).opacity(0.45), .clear],
                                   center: .top, startRadius: 20, endRadius: 620)
                }
            }
        }
        .overlay {
            if targeted {
                RoundedRectangle(cornerRadius: theme.brutal ? 0 : 12, style: .continuous)
                    .stroke(theme.accent, style: StrokeStyle(lineWidth: 2.5, dash: [8, 5]))
                    .padding(10)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: targeted)
        .dropDestination(for: URL.self) { urls, _ in
            guard !urls.isEmpty else { return false }
            store.importBooks(urls)
            return true
        } isTargeted: { targeted = $0 }
        .confirmationDialog("从书房移除《\(removing?.title ?? "")》？", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button("移除", role: .destructive) { if let book = removing { store.remove(book.id) } }
        } message: {
            Text("书房里的副本与阅读进度会被删除，原文件不受影响。")
        }
    }

    private var emptyShelf: some View {
        let tile = RoundedRectangle(cornerRadius: theme.brutal ? 0 : 14, style: .continuous)
        return VStack(spacing: 14) {
            ZStack {
                tile.fill(theme.ink.opacity(theme.brutal ? 0.06 : 0.045))
                    .overlay(tile.strokeBorder(theme.borderColor, lineWidth: theme.borderWidth))
                    .frame(width: 68, height: 68)
                Image(systemName: "books.vertical")
                    .font(.system(size: 28, weight: theme.brutal ? .bold : .regular))
                    .foregroundStyle(theme.ink.opacity(0.55))
            }
            Text("书架还空着")
                .font(.system(size: 16, weight: theme.titleWeight, design: theme.titleDesign))
                .foregroundStyle(theme.ink)
            Text("PDF")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(theme.faint)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("书房").font(.system(size: 23, weight: theme.titleWeight, design: theme.titleDesign)).foregroundStyle(theme.ink)
                Text("\(store.shelf.books.count) 本").font(.system(size: 12, design: theme.bodyDesign)).foregroundStyle(theme.faint)
                    .contentTransition(.numericText())
            }
            if let message = store.message {
                HStack(spacing: 6) {
                    Text(message).font(.system(size: 11, design: theme.bodyDesign)).foregroundStyle(theme.accent).lineLimit(1)
                    Button { store.message = nil } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)) }
                        .buttonStyle(.plain).foregroundStyle(theme.faint)
                }
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: theme.brutal ? 0 : 99, style: .continuous))
            }
            Spacer()
            AddBookButton(theme: theme, action: pick)
        }
        .padding(.leading, 84).padding(.trailing, Self.inset).padding(.top, 12).padding(.bottom, 12)
    }

    private func rows(width: CGFloat) -> [[Book]] {
        let usable = width - Self.inset * 2 - Self.rowInset * 2 - 3
        let count = max(1, Int((usable + Self.gap) / (BookCover.size.width + Self.gap)))
        let books = store.ordered
        return stride(from: 0, to: books.count, by: count).map { Array(books[$0..<min($0 + count, books.count)]) }
    }

    private func shelfRow(_ row: [Book]) -> some View {
        HStack(alignment: .top, spacing: Self.gap) {
            ForEach(row) { book in
                VStack(spacing: 0) {
                    BookCover(book: book, image: store.cover(of: book), theme: theme) { removing = book }
                    Spacer().frame(height: 23)
                    VStack(spacing: 4) {
                        Text(book.title).font(.system(size: 12.5, weight: theme.brutal ? .bold : .medium, design: theme.titleDesign))
                            .foregroundStyle(theme.ink).lineLimit(2)
                        bookStatus(book)
                    }
                    .multilineTextAlignment(.center).frame(width: BookCover.size.width)
                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { open(book) }
                .help(book.author.map { "\(book.title) · \($0)" } ?? book.title)
            }
        }
        .padding(.horizontal, Self.rowInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .top) {
            shelfPlank.padding(.top, BookCover.size.height)
        }
    }

    private var shelfPlank: some View {
        let shape = RoundedRectangle(cornerRadius: theme.shelfRadius, style: .continuous)
        let edgeShape = UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: theme.shelfRadius,
            bottomTrailingRadius: theme.shelfRadius,
            topTrailingRadius: 0
        )
        return ZStack(alignment: .bottom) {
            shape
                .fill(LinearGradient(colors: [theme.shelf.opacity(theme.brutal ? 1 : 0.92), theme.shelf], startPoint: .top, endPoint: .bottom))
                .frame(height: 14)
                .overlay(alignment: .top) {
                    if !theme.brutal {
                        Rectangle().fill(.white.opacity(0.22)).frame(height: 1)
                    }
                }
            edgeShape
                .fill(theme.shelfEdge).frame(height: 4.5)
        }
        .overlay {
            if theme.brutal {
                shape.strokeBorder(theme.borderColor, lineWidth: theme.borderWidth)
            }
        }
        .shadow(
            color: theme.brutal ? theme.ink.opacity(0.42) : .black.opacity(0.20),
            radius: theme.brutal ? 0 : 5,
            x: theme.brutal ? 2.5 : 0,
            y: theme.brutal ? 2.5 : 4
        )
    }

    @ViewBuilder private func bookStatus(_ book: Book) -> some View {
        if book.openedAt == nil {
            Text("未读").font(.system(size: 10.5, design: theme.bodyDesign)).foregroundStyle(theme.faint)
        } else if book.currentPage >= book.pages - 1 {
            Text("已读完").font(.system(size: 10.5, weight: theme.brutal ? .bold : .medium, design: theme.bodyDesign)).foregroundStyle(theme.accent)
        } else {
            let ratio = book.progress
            let barShape = RoundedRectangle(cornerRadius: theme.brutal ? 0 : 99, style: .continuous)
            HStack(spacing: 5) {
                ZStack(alignment: .leading) {
                    barShape.fill(theme.ink.opacity(0.14)).frame(width: 34, height: 3)
                    barShape.fill(theme.accent).frame(width: max(3, 34 * ratio), height: 3)
                }
                Text("\(min(99, Int((ratio * 100).rounded())))%").font(.system(size: 10, design: .monospaced)).monospacedDigit()
                    .foregroundStyle(theme.faint)
            }
        }
    }

    private func pick() {
        let urls = PDFFile.pick(prompt: "放上书架")
        if !urls.isEmpty { store.importBooks(urls) }
    }
}

private struct AddBookButton: View {
    let theme: BookTheme
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.brutal ? 0 : 99, style: .continuous)
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "plus").font(.system(size: 11, weight: .semibold))
                Text("添加书").font(.system(size: 12.5, weight: theme.brutal ? .bold : .medium, design: theme.titleDesign))
            }
            .foregroundStyle(theme.ink)
            .padding(.horizontal, 13).padding(.vertical, 5.5)
            .background(theme.ink.opacity(hovered ? 0.12 : 0.06), in: shape)
            .overlay(shape.strokeBorder(theme.brutal ? theme.borderColor : theme.ink.opacity(hovered ? 0.28 : 0.16), lineWidth: theme.borderWidth))
            .shadow(color: theme.brutal ? theme.ink.opacity(hovered ? 0.45 : 0.30) : .clear, radius: 0, x: theme.brutal ? 2 : 0, y: theme.brutal ? 2 : 0)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
    }
}
