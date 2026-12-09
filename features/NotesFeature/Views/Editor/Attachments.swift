import AppKit
import PDFKit
import FeatureKit

@MainActor
enum Attachments {
    static func make(_ kind: Kind, name: String, style: NoteStyle, resolve: (String) -> URL) -> NSTextAttachment {
        let attachment = NSTextAttachment()
        switch kind {
        case .image(let path): attachment.attachmentCell = ImageCell(url: resolve(path), radius: style.radius, line: style.line)
        case .pdf(let path): attachment.attachmentCell = PDFCardCell(url: resolve(path), name: name.isEmpty ? resolve(path).lastPathComponent : name, style: style)
        default: attachment.attachmentCell = DividerCell(color: style.line, thickness: max(1, style.borderWidth))
        }
        return attachment
    }
}

class BlockCell: NSTextAttachmentCell {
    func height(for width: CGFloat) -> CGFloat { 0 }

    override func cellFrame(for textContainer: NSTextContainer, proposedLineFragment lineFrag: NSRect, glyphPosition position: NSPoint,
                            characterIndex charIndex: Int) -> NSRect {
        let width = max(lineFrag.width - position.x - 4, 40)
        return MainActor.assumeIsolated { NSRect(x: 0, y: 0, width: width, height: height(for: width)) }
    }

    override func wantsToTrackMouse() -> Bool { false }
}

final class DividerCell: BlockCell {
    let color: NSColor
    let thickness: CGFloat
    init(color: NSColor, thickness: CGFloat = 1) { self.color = color; self.thickness = thickness; super.init(textCell: "") }
    required init(coder: NSCoder) { fatalError() }

    override func height(for width: CGFloat) -> CGFloat { 13 }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        color.setFill()
        NSRect(x: cellFrame.minX, y: cellFrame.midY.rounded(), width: cellFrame.width, height: thickness).fill()
    }
}

final class ImageCell: BlockCell {
    let url: URL
    let radius: CGFloat
    let line: NSColor
    private let picture: NSImage?
    init(url: URL, radius: CGFloat = 6, line: NSColor = .secondaryLabelColor) {
        self.url = url; self.radius = radius; self.line = line; picture = NSImage(contentsOf: url); super.init(textCell: "")
    }
    required init(coder: NSCoder) { fatalError() }

    private func fitted(_ width: CGFloat) -> NSSize {
        guard let size = picture?.size, size.width > 0 else { return NSSize(width: width, height: 40) }
        let w = min(width, size.width)
        return NSSize(width: w, height: (size.height * w / size.width).rounded())
    }

    override func height(for width: CGFloat) -> CGFloat { fitted(width).height }

    override func cellFrame(for textContainer: NSTextContainer, proposedLineFragment lineFrag: NSRect, glyphPosition position: NSPoint,
                            characterIndex charIndex: Int) -> NSRect {
        let width = max(lineFrag.width - position.x - 4, 40)
        return MainActor.assumeIsolated { NSRect(origin: .zero, size: fitted(width)) }
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        let r = radius == 0 ? 0 : min(radius, 6)
        guard let picture else {
            line.setStroke()
            NSBezierPath(roundedRect: cellFrame.insetBy(dx: 1, dy: 1), xRadius: r, yRadius: r).stroke()
            return
        }
        let path = NSBezierPath(roundedRect: cellFrame, xRadius: r, yRadius: r)
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        picture.draw(in: cellFrame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        NSGraphicsContext.restoreGraphicsState()
    }
}

final class PDFCardCell: BlockCell {
    let url: URL
    let name: String
    let style: NoteStyle
    private lazy var thumbnail: NSImage? = {
        (try? PDFFile.open(url)).flatMap { PDFFile.thumbnailPNG($0, size: NSSize(width: 72, height: 96)) }.flatMap(NSImage.init(data:))
    }()

    init(url: URL, name: String, style: NoteStyle) { self.url = url; self.name = name; self.style = style; super.init(textCell: "") }
    required init(coder: NSCoder) { fatalError() }

    override func height(for width: CGFloat) -> CGFloat { 70 }

    override func cellFrame(for textContainer: NSTextContainer, proposedLineFragment lineFrag: NSRect, glyphPosition position: NSPoint,
                            characterIndex charIndex: Int) -> NSRect {
        NSRect(x: 0, y: 0, width: min(420, max(lineFrag.width - position.x - 4, 200)), height: 70)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        let r = style.radius == 0 ? 0 : max(style.radius, 6)
        let card = NSBezierPath(roundedRect: cellFrame.insetBy(dx: 0.5, dy: 0.5), xRadius: r, yRadius: r)
        style.card.setFill(); card.fill()
        style.line.setStroke(); card.lineWidth = style.borderWidth; card.stroke()
        let thumb = NSRect(x: cellFrame.minX + 10, y: cellFrame.minY + 9, width: 39, height: 52)
        if let thumbnail { thumbnail.draw(in: thumb, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil) }
        style.line.setStroke(); NSBezierPath(rect: thumb).stroke()
        let title: [NSAttributedString.Key: Any] = [.font: style.font(size: 13.5, weight: .medium), .foregroundColor: style.ink]
        let caption: [NSAttributedString.Key: Any] = [.font: style.font(size: 11), .foregroundColor: style.faint]
        let x = thumb.maxX + 12, width = cellFrame.maxX - x - 12
        (name as NSString).draw(with: NSRect(x: x, y: cellFrame.minY + 16, width: width, height: 18),
                                                 options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: title)
        ("PDF" as NSString).draw(at: NSPoint(x: x, y: cellFrame.minY + 38), withAttributes: caption)
    }
}
