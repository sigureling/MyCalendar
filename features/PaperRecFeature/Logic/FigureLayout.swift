import Foundation
import CoreGraphics

struct TextLine {
    let text: String
    let frame: CGRect
}

enum FigureLayout {
    static func isCaption(_ text: String) -> Bool {
        text.prefixMatch(of: /(?i)(figure|fig\.)\s*\d+\s*[:.|]/) != nil
    }

    static func regions(lines: [TextLine], minHeight: CGFloat = 48) -> [CGRect] {
        guard let left = lines.map(\.frame.minX).min(), let right = lines.map(\.frame.maxX).max(),
              let top = lines.map(\.frame.maxY).max() else { return [] }
        let width = right - left, middle = (left + right) / 2
        let twoColumns = lines.filter { $0.frame.width > width * 0.6 }.count * 4 < lines.count
        return lines.filter { isCaption($0.text) }.compactMap { caption in
            var lo = left, hi = right
            if twoColumns, caption.frame.maxX <= middle + 4 { hi = middle }
            if twoColumns, caption.frame.minX >= middle - 4 { lo = middle }
            let bottom = caption.frame.maxY + 2
            let ceiling = lines
                .filter { $0.frame.minY > caption.frame.maxY && $0.frame.maxX > lo && $0.frame.minX < hi }
                .sorted { $0.frame.minY < $1.frame.minY }
                .first { isCaption($0.text) || ($0.frame.width >= (hi - lo) * 0.85 && $0.text.count >= 40) }
                .map { $0.frame.minY - 2 } ?? top
            let height = ceiling - bottom
            guard height >= minHeight, height >= (hi - lo) * 0.12 else { return nil }
            return CGRect(x: lo, y: bottom, width: hi - lo, height: height)
        }
    }
}
