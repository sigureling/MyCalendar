import AppKit
import PDFKit

@MainActor
final class BookStage: NSView {
    typealias Sheet = (page: Int, rect: CGRect)
    let document: PDFDocument
    let flipHost: NSView = PassView()
    var onLayout: () -> Void = {}
    var theme: BookTheme { didSet { guard theme != oldValue else { return }; cache.removeAllObjects(); needsDisplay = true } }
    private(set) var index = 0
    private(set) var twoUp = false
    private(set) var visible: [Sheet] = []
    private let cache = NSCache<NSString, NSImage>()
    private var lastSize: CGSize = .zero

    init(document: PDFDocument, theme: BookTheme) {
        self.document = document
        self.theme = theme
        cache.totalCostLimit = 64 * 1024 * 1024
        super.init(frame: .zero)
        wantsLayer = true
        flipHost.wantsLayer = true
        addSubview(flipHost)
    }

    required init?(coder: NSCoder) { nil }

    var current: Int {
        if let last = visible.last?.page, last == document.pageCount - 1 { return last }
        return visible.first?.page ?? index
    }

    var progress: Double { Double((visible.last?.page ?? index) + 1) / Double(max(document.pageCount, 1)) }

    func show(_ page: Int) {
        index = page
        arrange()
    }

    func image(_ sheet: Sheet) -> NSImage? {
        guard let page = document.page(at: sheet.page) else { return nil }
        let hingeLeft = !PageSpread.isLeft(sheet.page, twoUp: twoUp)
        let scale = window?.backingScaleFactor ?? 2
        let key = "\(sheet.page)-\(hingeLeft)-\(Int(sheet.rect.width))x\(Int(sheet.rect.height))@\(Int(scale))" as NSString
        if let image = cache.object(forKey: key) { return image }
        let image = PageArt.image(page, size: sheet.rect.size, scale: scale, tint: theme.paperTint, shade: theme.shadow, hingeLeft: hingeLeft)
        let cost = max(1, Int(sheet.rect.width * scale) * Int(sheet.rect.height * scale) * 4)
        cache.setObject(image, forKey: key, cost: cost)
        return image
    }

    override func layout() {
        super.layout()
        flipHost.frame = bounds
        guard bounds.size != lastSize else { return }
        lastSize = bounds.size
        arrange()
        onLayout()
    }

    private func arrange() {
        let area = NSRect(x: 64, y: 56, width: max(bounds.width - 128, 1), height: max(bounds.height - 120, 1))
        twoUp = area.width >= 900
        let pages = PageSpread.pages(at: index, count: document.pageCount, twoUp: twoUp)
        guard let first = pages.first.flatMap(document.page(at:)) else { visible = []; return }
        let size = PageArt.size(first)
        let scale = min(area.width / (size.width * (twoUp ? 2 : 1)), area.height / max(size.height, 1))
        let height = (size.height * scale).rounded()
        let y = (area.midY - height / 2).rounded()
        let spine = area.midX.rounded()
        visible = pages.compactMap { number in
            guard let page = document.page(at: number) else { return nil }
            let natural = PageArt.size(page)
            let width = (natural.width / max(natural.height, 1) * height).rounded()
            let x = !twoUp ? (area.midX - width / 2).rounded() : PageSpread.isLeft(number, twoUp: true) ? spine - width : spine
            return (number, NSRect(x: x, y: y, width: width, height: height))
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        theme.desk.setFill()
        bounds.fill()
        if !theme.brutal {
            NSGradient(starting: theme.deskGlow, ending: theme.desk)?.draw(in: bounds, relativeCenterPosition: NSPoint(x: 0, y: 0.25))
        }
        guard let spread = visible.map(\.rect).reduce(nil, { $0?.union($1) ?? $1 }) else { return }
        let left = (1 + 6 * progress).rounded(), right = (1 + 6 * (1 - progress)).rounded()
        let block = NSRect(x: spread.minX - left, y: spread.minY, width: spread.width + left + right, height: spread.height)
        let coverRim = block.insetBy(dx: -3.5, dy: -2.5)
        let rimRadius: CGFloat = theme.brutal ? 0 : 4
        let coverPath = NSBezierPath(roundedRect: coverRim, xRadius: rimRadius, yRadius: rimRadius)
        let coverShadowColor = theme.shadow.withAlphaComponent(theme.brutal ? 0.45 : 0.24)
        let coverShadowBlur: CGFloat = theme.brutal ? 0 : 24
        let coverShadowOffset = theme.brutal ? NSSize(width: 5, height: -5) : NSSize(width: 0, height: -5)
        withShadow(coverShadowColor, blur: coverShadowBlur, offset: coverShadowOffset) {
            NSColor(theme.shelfEdge).setFill()
            coverPath.fill()
        }
        if theme.brutal {
            NSColor(theme.ink).withAlphaComponent(0.84).setStroke()
            coverPath.lineWidth = 1.5
            coverPath.stroke()
        }
        let spine = twoUp ? (bounds.width / 2).rounded() : spread.minX
        let ribbonX = min(spine + 26, spread.maxX - 35)
        drawRibbon(x: max(spread.minX + 12, ribbonX), bottom: spread.minY)
        withShadow(theme.shadow.withAlphaComponent(theme.brutal ? 0.24 : 0.18), blur: theme.brutal ? 0 : 3, offset: NSSize(width: 0, height: -1)) {
            theme.pageEdge.setFill()
            block.fill()
        }
        theme.pageLine.setFill()
        for (start, depth) in [(block.minX, left), (spread.maxX, right)] where depth > 1 {
            var x = start + 0.5
            while x < start + depth { NSRect(x: x, y: block.minY, width: 0.5, height: block.height).fill(); x += 1.5 }
        }
        for sheet in visible { image(sheet)?.draw(in: sheet.rect) }
        if twoUp, visible.count > 1 {
            let fold = NSRect(x: spine - 16, y: spread.minY, width: 32, height: spread.height)
            NSGradient(colors: [
                .clear,
                theme.shadow.withAlphaComponent(0.11),
                .white.withAlphaComponent(0.12),
                theme.shadow.withAlphaComponent(0.08),
                .clear,
            ], atLocations: [0, 0.46, 0.50, 0.54, 1], colorSpace: .sRGB)?.draw(in: fold, angle: 0)
            theme.shadow.withAlphaComponent(theme.brutal ? 0.28 : 0.16).setFill()
            NSRect(x: spine - 0.5, y: spread.minY, width: 1, height: spread.height).fill()
        }
    }

    private func drawRibbon(x: CGFloat, bottom: CGFloat) {
        let width: CGFloat = 9, length: CGFloat = 30
        let path = NSBezierPath()
        path.move(to: NSPoint(x: x, y: bottom + 4))
        path.line(to: NSPoint(x: x, y: bottom - length))
        path.line(to: NSPoint(x: x + width / 2, y: bottom - length + 6))
        path.line(to: NSPoint(x: x + width, y: bottom - length))
        path.line(to: NSPoint(x: x + width, y: bottom + 4))
        path.close()
        withShadow(theme.shadow.withAlphaComponent(0.25), blur: 2, offset: NSSize(width: 1, height: -1)) {
            theme.ribbon.setFill()
            path.fill()
        }
        NSGradient(starting: .white.withAlphaComponent(0.18), ending: .clear)?.draw(in: path, angle: 0)
    }

    private func withShadow(_ color: NSColor, blur: CGFloat, offset: NSSize, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = color
        shadow.shadowBlurRadius = blur
        shadow.shadowOffset = offset
        shadow.set()
        body()
        NSGraphicsContext.restoreGraphicsState()
    }
}

private final class PassView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
