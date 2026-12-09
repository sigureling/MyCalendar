import AppKit
import PDFKit

enum PageArt {
    static func size(_ page: PDFPage) -> CGSize {
        let box = page.bounds(for: .cropBox).size
        return page.rotation % 180 == 0 ? box : CGSize(width: box.height, height: box.width)
    }

    static func image(_ page: PDFPage, size: CGSize, scale: CGFloat, tint: NSColor, shade: NSColor, hingeLeft: Bool) -> NSImage {
        let natural = Self.size(page)
        let pw = max(1, Int((size.width * scale).rounded())), ph = max(1, Int((size.height * scale).rounded()))
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pw, pixelsHigh: ph, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
            return NSImage(size: size)
        }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        if let graphics = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = graphics
            let rect = NSRect(origin: .zero, size: size)
            let context = graphics.cgContext
            tint.setFill()
            rect.fill()
            context.saveGState()
            context.scaleBy(x: rect.width / max(natural.width, 1), y: rect.height / max(natural.height, 1))
            context.setBlendMode(.multiply)
            page.transform(context, for: .cropBox)
            page.draw(with: .cropBox, to: context)
            context.restoreGState()
            let hinge = NSGradient(colors: [shade.withAlphaComponent(0.24), shade.withAlphaComponent(0.06), .clear],
                                   atLocations: [0, 0.6, 1], colorSpace: .sRGB)
            let outer = NSGradient(starting: .clear, ending: shade.withAlphaComponent(0.06))
            let angle = hingeLeft ? 0.0 : 180
            hinge?.draw(in: NSRect(x: hingeLeft ? 0 : rect.width - 44, y: 0, width: 44, height: rect.height), angle: angle)
            outer?.draw(in: NSRect(x: hingeLeft ? rect.width - 18 : 0, y: 0, width: 18, height: rect.height), angle: angle)
        }
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: size)
        image.addRepresentation(rep)
        return image
    }
}
