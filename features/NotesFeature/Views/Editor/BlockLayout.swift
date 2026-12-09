import AppKit

final class BlockLayout: NSLayoutManager {
    var style = NoteStyle.plain {
        didSet { pageIconCache = nil }
    }
    private var pageIconCache: (size: CGFloat, color: NSColor, image: NSImage)?

    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
        guard let storage = textStorage, let container = textContainers.first, storage.length > 0 else { return }
        let ns = storage.string as NSString
        let chars = ns.paragraphRange(for: characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil))
        storage.enumerateAttribute(.noteBlock, in: chars) { value, range, _ in
            guard let info = value as? BlockInfo else { return }
            let glyphs = glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            guard glyphs.length > 0 || range.length > 0 else { return }
            var first = lineFragmentRect(forGlyphAt: min(glyphs.location, max(numberOfGlyphs - 1, 0)), effectiveRange: nil)
            first.origin.x += origin.x; first.origin.y += origin.y
            var block = boundingRect(forGlyphRange: glyphs, in: container)
            block.origin.x += origin.x; block.origin.y += origin.y
            let lead = origin.x + container.lineFragmentPadding + CGFloat(info.depth) * Metrics.indent
            let right = origin.x + container.size.width - container.lineFragmentPadding
            let font = storage.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont ?? .systemFont(ofSize: Metrics.bodySize)
            let baseline = first.minY + (glyphs.length > 0 ? location(forGlyphAt: glyphs.location).y : font.ascender)
            let mid = baseline - font.xHeight / 2
            draw(info, range: range, block: block, lead: lead, right: right, mid: mid, font: font, storage: storage)
        }
    }

    private func draw(_ info: BlockInfo, range: NSRange, block: NSRect, lead: CGFloat, right: CGFloat, mid: CGFloat, font: NSFont, storage: NSTextStorage) {
        let ink = style.ink.withAlphaComponent(0.78)
        switch info.kind {
        case .bullet:
            ink.setFill()
            let r: CGFloat = info.depth % 3 == 1 ? 2.6 : 3
            let dot = NSRect(x: lead + 10 - r, y: mid - r, width: r * 2, height: r * 2)
            info.depth % 3 == 1 ? NSBezierPath(ovalIn: dot.insetBy(dx: 0.5, dy: 0.5)).stroke() : (info.depth % 3 == 2 ? NSBezierPath(rect: dot.insetBy(dx: 0.4, dy: 0.4)).fill() : NSBezierPath(ovalIn: dot).fill())
        case .numbered:
            let label = "\(ordinal(at: range.location, info: info, storage: storage))." as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: font.pointSize, weight: .regular), .foregroundColor: ink]
            let size = label.size(withAttributes: attrs)
            label.draw(at: NSPoint(x: lead + Metrics.indent - size.width - 5, y: mid - size.height / 2 + 0.5), withAttributes: attrs)
        case .todo(let done):
            let box = NSRect(x: lead + 3, y: mid - 7, width: 14, height: 14)
            let checkRadius: CGFloat = style.radius == 0 ? 0 : 3
            let path = NSBezierPath(roundedRect: box, xRadius: checkRadius, yRadius: checkRadius)
            if done {
                style.accent.setFill(); path.fill()
                let check = NSBezierPath()
                check.move(to: NSPoint(x: box.minX + 3.2, y: box.midY))
                check.line(to: NSPoint(x: box.minX + 6, y: box.maxY - 3.6))
                check.line(to: NSPoint(x: box.maxX - 3, y: box.minY + 3.6))
                check.lineWidth = 1.8; check.lineCapStyle = .round; check.lineJoinStyle = .round
                NSColor.white.setStroke(); check.stroke()
            } else {
                ink.setStroke(); path.lineWidth = 1.3; path.stroke()
            }
        case .toggle(let open):
            let tri = NSBezierPath()
            let c = NSPoint(x: lead + 10, y: mid)
            if open {
                tri.move(to: NSPoint(x: c.x - 4.5, y: c.y - 2.5)); tri.line(to: NSPoint(x: c.x + 4.5, y: c.y - 2.5)); tri.line(to: NSPoint(x: c.x, y: c.y + 3.5))
            } else {
                tri.move(to: NSPoint(x: c.x - 2.5, y: c.y - 4.5)); tri.line(to: NSPoint(x: c.x + 3.5, y: c.y)); tri.line(to: NSPoint(x: c.x - 2.5, y: c.y + 4.5))
            }
            tri.close()
            (info.hidden.isEmpty && !open ? ink.withAlphaComponent(0.4) : ink).setFill(); tri.fill()
        case .quote:
            style.ink.setFill()
            NSRect(x: lead + 1, y: block.minY + 2, width: 3, height: block.height - 4).fill()
        case .callout, .code:
            let rect = NSRect(x: lead, y: block.minY - 8, width: right - lead, height: block.height + 16)
            let boxRadius = style.radius == 0 ? 0 : min(style.radius, 6)
            let box = NSBezierPath(roundedRect: rect, xRadius: boxRadius, yRadius: boxRadius)
            (info.kind.isCode ? style.codeWash : style.wash).setFill(); box.fill()
            if style.borderWidth > 1 { style.line.setStroke(); box.lineWidth = style.borderWidth; box.stroke() }
            guard case .callout(let icon) = info.kind else { return }
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: font.pointSize + 2)]
            let size = (icon as NSString).size(withAttributes: attrs)
            (icon as NSString).draw(at: NSPoint(x: lead + 14, y: mid - size.height / 2), withAttributes: attrs)
        case .page:
            if let tinted = pageIcon(size: font.pointSize, color: ink) {
                tinted.draw(in: NSRect(x: lead + 2, y: mid - tinted.size.height / 2, width: tinted.size.width, height: tinted.size.height),
                            from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            }
        default: break
        }
    }

    private func pageIcon(size: CGFloat, color: NSColor) -> NSImage? {
        if let cached = pageIconCache, cached.size == size, cached.color == color { return cached.image }
        guard let icon = NSImage(systemSymbolName: "doc.text", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: size, weight: .regular)) else { return nil }
        let tinted = NSImage(size: icon.size, flipped: false) { rect in
            icon.draw(in: rect); color.set(); rect.fill(using: .sourceAtop); return true
        }
        pageIconCache = (size, color, tinted)
        return tinted
    }

    private func ordinal(at location: Int, info: BlockInfo, storage: NSTextStorage) -> Int {
        let ns = storage.string as NSString
        var count = 1, cursor = location
        while cursor > 0 {
            let previous = ns.paragraphRange(for: NSRange(location: cursor - 1, length: 0))
            cursor = previous.location
            guard let other = storage.attribute(.noteBlock, at: previous.location, effectiveRange: nil) as? BlockInfo else { break }
            if other.depth > info.depth { continue }
            guard other.depth == info.depth, other.kind == .numbered else { break }
            count += 1
        }
        return count
    }
}
