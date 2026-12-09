import CoreGraphics

enum WindowLayout {
    static let marginTop: CGFloat = 12
    static let marginRight: CGFloat = 16
    static let marginBottom: CGFloat = 12
    static let minSize = CGSize(width: 720, height: 560)
    static let defaultWidth: CGFloat = 960

    enum Edge: Sendable {
        case left, bottom, bottomLeft
    }

    static func defaultSize(in visible: CGRect) -> CGSize {
        clamped(CGSize(width: defaultWidth, height: visible.height), in: visible)
    }

    static func frame(size: CGSize, in visible: CGRect) -> CGRect {
        let s = clamped(size, in: visible)
        return CGRect(x: visible.maxX - marginRight - s.width, y: visible.maxY - marginTop - s.height, width: s.width, height: s.height)
    }

    static func resized(_ frame: CGRect, grabbing edge: Edge, by delta: CGPoint, in visible: CGRect) -> CGRect {
        var minX = frame.minX
        var minY = frame.minY
        if edge == .left || edge == .bottomLeft {
            minX = min(max(frame.minX + delta.x, visible.minX), frame.maxX - minimumWidth(in: visible))
        }
        if edge == .bottom || edge == .bottomLeft {
            minY = min(max(frame.minY + delta.y, visible.minY + marginBottom), frame.maxY - minimumHeight(in: visible))
        }
        return CGRect(x: minX, y: minY, width: frame.maxX - minX, height: frame.maxY - minY)
    }

    static func clamped(_ size: CGSize, in visible: CGRect) -> CGSize {
        let maxWidth = visible.width - marginRight, maxHeight = visible.height - marginTop - marginBottom
        return CGSize(width: min(max(size.width, minimumWidth(in: visible)), maxWidth),
                      height: min(max(size.height, minimumHeight(in: visible)), maxHeight))
    }

    static func minimumWidth(in visible: CGRect) -> CGFloat { min(minSize.width, visible.width - marginRight) }

    static func minimumHeight(in visible: CGRect) -> CGFloat {
        min(minSize.height, visible.height - marginTop - marginBottom)
    }
}
