import CoreGraphics

struct GridLayout: Equatable, Sendable {
    static let spacing: CGFloat = 4
    static let gutterWidth: CGFloat = 26
    static let weekInset: CGFloat = gutterWidth + spacing
    static let dayRowHeight: CGFloat = 19
    static let cellPaddingTop: CGFloat = 6
    static let cellPaddingBottom: CGFloat = 6

    let cellWidth: CGFloat
    let cellHeight: CGFloat

    init(size: CGSize, rows: Int, gutter: Bool = false) {
        let inset = gutter ? Self.weekInset : 0
        cellWidth = max(10, (size.width - inset - Self.spacing * 6) / 7)
        cellHeight = max(10, (size.height - Self.spacing * CGFloat(rows - 1)) / CGFloat(rows))
    }
}
