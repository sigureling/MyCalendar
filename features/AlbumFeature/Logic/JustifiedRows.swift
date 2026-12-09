import CoreGraphics

struct JustifiedRow: Equatable, Sendable {
    let items: Range<Int>
    let height: CGFloat
}

enum JustifiedRows {
    static func layout(_ aspects: [CGFloat], width: CGFloat, target: CGFloat, spacing: CGFloat) -> [JustifiedRow] {
        guard width > 0, target > 0 else { return [] }
        var rows: [JustifiedRow] = [], start = 0, sum: CGFloat = 0
        for (index, aspect) in aspects.enumerated() {
            sum += clamp(aspect)
            let height = (width - CGFloat(index - start) * spacing) / sum
            if height <= target {
                rows.append(JustifiedRow(items: start..<index + 1, height: height))
                start = index + 1
                sum = 0
            }
        }
        if start < aspects.count { rows.append(JustifiedRow(items: start..<aspects.count, height: target)) }
        return rows
    }

    static func clamp(_ aspect: CGFloat) -> CGFloat { aspect.isFinite ? min(max(aspect, 0.3), 4) : 1 }
}
