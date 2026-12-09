import AppKit
import UniformTypeIdentifiers
import FeatureKit

extension BlockTextView {
    func characterIndex(at point: NSPoint) -> Int? {
        guard let layout = layoutManager, let container = textContainer, ns.length > 0 else { return nil }
        let local = NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y)
        let glyph = layout.glyphIndex(for: local, in: container)
        return layout.characterIndexForGlyph(at: glyph)
    }

    func firstLineRect(_ location: Int) -> NSRect {
        guard let layout = layoutManager, layout.numberOfGlyphs > 0 else { return NSRect(x: textContainerOrigin.x, y: textContainerOrigin.y, width: 0, height: 22) }
        let glyph = layout.glyphIndexForCharacter(at: min(location, max(ns.length - 1, 0)))
        var rect = layout.lineFragmentRect(forGlyphAt: min(glyph, layout.numberOfGlyphs - 1), effectiveRange: nil)
        rect.origin.x += textContainerOrigin.x; rect.origin.y += textContainerOrigin.y
        return rect
    }

    func rect(of range: NSRange) -> NSRect {
        guard let layout = layoutManager, let container = textContainer else { return .zero }
        var rect = layout.boundingRect(forGlyphRange: layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil), in: container)
        rect.origin.x += textContainerOrigin.x; rect.origin.y += textContainerOrigin.y
        return rect
    }

    private func markerHit(_ point: NSPoint) -> Int? {
        guard let index = characterIndex(at: point), let info = info(at: index) else { return nil }
        switch info.kind {
        case .todo, .toggle: break
        default: return nil
        }
        let p = paragraph(at: index), line = firstLineRect(p.location)
        let lead = textContainerOrigin.x + CGFloat(info.depth) * Metrics.indent
        return point.x >= lead && point.x < lead + Metrics.indent && point.y >= line.minY && point.y < line.maxY ? p.location : nil
    }

    private func attachmentHit(_ point: NSPoint) -> NSTextAttachmentCell? {
        guard let index = characterIndex(at: point), index < ns.length, ns.character(at: index) == 0xFFFC,
              rect(of: NSRange(location: index, length: 1)).contains(point) else { return nil }
        return (textStorage?.attribute(.attachment, at: index, effectiveRange: nil) as? NSTextAttachment)?.attachmentCell as? NSTextAttachmentCell
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let location = markerHit(point) { toggleMarker(at: location); return }
        if event.clickCount == 2, let card = attachmentHit(point) as? PDFCardCell { onOpenPDF(card.url, card.name); return }
        super.mouseDown(with: event)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self && area.options.contains(.mouseMoved) { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        let point = convert(event.locationInWindow, from: nil)
        if markerHit(point) != nil || attachmentHit(point) is PDFCardCell { NSCursor.pointingHand.set() }
        if tableButtons.contains(point) { return }
        guard let index = characterIndex(at: point), let info = info(at: index) else { handle.isHidden = true; tableButtons.hide(); return }
        let block = blockRange(at: index)
        let area = rect(of: block)
        let isTable: Bool = if case .table = info.kind { true } else { false }
        let bottomPad: CGFloat = isTable ? 24 : 4
        guard point.y >= area.minY - 4, point.y <= area.maxY + bottomPad else { handle.isHidden = true; tableButtons.hide(); return }
        handle.location = block.location
        let line = firstLineRect(block.location)
        handle.frame = NSRect(x: textContainerOrigin.x + CGFloat(info.depth) * Metrics.indent - 46, y: line.minY + (min(line.height, 30) - 22) / 2, width: 42, height: 22)
        handle.isHidden = false
        if isTable { tableButtons.show(around: area, location: block.location, in: self) } else { tableButtons.hide() }
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        let point = convert(event.locationInWindow, from: nil)
        if !handle.frame.contains(point) { handle.isHidden = true }
        if !tableButtons.contains(point) { tableButtons.hide() }
    }

    func addBelowHovered() {
        insertBlocks([Block(.paragraph)], after: handle.location, caretInFirst: true)
        window?.makeFirstResponder(self)
        let at = selectedRange().location
        insertText("/", replacementRange: selectedRange())
        if slash.isOpen { slash.markAutoInserted() } else { slash.open(at: at, in: self, autoInserted: true) }
    }

    func dragHovered(_ event: NSEvent) {
        let source = subtree(at: handle.location)
        dragSource = source
        let item = NSPasteboardItem()
        item.setString("\(source.location)", forType: .noteBlockDrag)
        let dragging = NSDraggingItem(pasteboardWriter: item)
        let area = rect(of: source).intersection(visibleRect)
        let image = NSImage(size: area.size)
        if let rep = bitmapImageRepForCachingDisplay(in: area) {
            cacheDisplay(in: area, to: rep)
            image.addRepresentation(rep)
        }
        dragging.setDraggingFrame(area, contents: image)
        beginDraggingSession(with: [dragging], event: event, source: self)
    }

    override func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        dragSource != nil ? .move : super.draggingSession(session, sourceOperationMaskFor: context)
    }

    override func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        dragSource = nil
        indicator.isHidden = true
        super.draggingSession(session, endedAt: screenPoint, operation: operation)
    }

    private func fileURLs(_ pasteboard: NSPasteboard) -> [URL] {
        (pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? [])
            .filter { Self.isImage($0) || $0.pathExtension.lowercased() == "pdf" }
    }

    static func isImage(_ url: URL) -> Bool { UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true }

    private func dropTarget(_ info: NSDraggingInfo) -> Int {
        let point = convert(info.draggingLocation, from: nil)
        guard let index = characterIndex(at: point) else { return ns.length }
        let block = blockRange(at: index)
        return point.y > rect(of: block).midY ? NSMaxRange(block) : block.location
    }

    private func showIndicator(at target: Int) {
        let y = target < ns.length ? firstLineRect(target).minY : rect(of: NSRange(location: max(ns.length - 1, 0), length: 1)).maxY
        let depth = target < ns.length ? CGFloat(info(at: target)?.depth ?? 0) : 0
        let x = textContainerOrigin.x + depth * Metrics.indent
        indicator.frame = NSRect(x: x, y: y - 1, width: bounds.width - x - textContainerOrigin.x, height: 2.5)
        indicator.isHidden = false
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if sender.draggingPasteboard.availableType(from: [.noteBlockDrag]) != nil {
            showIndicator(at: dropTarget(sender)); return .move
        }
        if !fileURLs(sender.draggingPasteboard).isEmpty { showIndicator(at: dropTarget(sender)); return .copy }
        indicator.isHidden = true
        return sender.draggingPasteboard.availableType(from: [.fileURL]) != nil ? [] : super.draggingUpdated(sender)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        indicator.isHidden = true
        super.draggingExited(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        indicator.isHidden = true
        let target = dropTarget(sender)
        if sender.draggingPasteboard.availableType(from: [.noteBlockDrag]) != nil, let source = dragSource {
            moveBlock(source, to: target)
            return true
        }
        let urls = fileURLs(sender.draggingPasteboard)
        guard !urls.isEmpty else { return sender.draggingPasteboard.availableType(from: [.fileURL]) != nil ? false : super.performDragOperation(sender) }
        let blocks = urls.compactMap(fileBlock)
        guard !blocks.isEmpty else { return false }
        let depth = target < ns.length ? info(at: target)?.depth ?? 0 : 0
        let out = render.string(blocks, depth: depth)
        breakUndoCoalescing()
        replace(NSRange(location: target, length: 0), with: out, caret: target + out.length)
        if blocks.last?.kind.isAttachment == true { appendTrailingParagraphIfNeeded(depth: depth) }
        return true
    }

    func fileBlock(_ url: URL) -> Block? {
        guard let link = importFile(url) else { return nil }
        return Self.isImage(url) ? Block(.image(link)) : Block(.pdf(link), InlineText(plain: url.lastPathComponent))
    }

    override func paste(_ sender: Any?) {
        let pb = NSPasteboard.general
        let files = fileURLs(pb).compactMap(fileBlock)
        if !files.isEmpty { replaceEmptyOrInsert(files); return }
        if pb.string(forType: .string) == nil, let image = NSImage(pasteboard: pb), let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]), let link = importPNG(png) {
            replaceEmptyOrInsert([Block(.image(link))])
            return
        }
        guard let text = pb.string(forType: .string) else { return }
        let blocks = Markdown.parse(text)
        if blocks.count <= 1, (blocks.first?.kind ?? .paragraph) == .paragraph || info(at: selectedRange().location)?.kind.isMultiParagraph == true {
            let body = info(at: selectedRange().location)?.kind.isCode == true ? InlineText(plain: text) : blocks.first?.text ?? InlineText(plain: text)
            insertText(render.inline(body, base: typingAttributes), replacementRange: selectedRange())
        } else {
            replaceEmptyOrInsert(blocks)
        }
    }

    override func copy(_ sender: Any?) {
        super.copy(sender)
        let sel = selectedRange()
        guard spansParagraphs(sel), let storage = textStorage else { return }
        let whole = NSRange(location: paragraph(at: sel.location).location, length: NSMaxRange(paragraph(at: NSMaxRange(sel) - 1)) - paragraph(at: sel.location).location)
        NSPasteboard.general.setString(Markdown.serialize(Render.collect(storage.attributedSubstring(from: whole))), forType: .string)
    }

    override func cut(_ sender: Any?) {
        copy(sender)
        doCommand(by: #selector(deleteBackward(_:)))
    }

    override func resignFirstResponder() -> Bool {
        dismissPanels()
        return super.resignFirstResponder()
    }

    func choose(_ item: SlashItem) {
        let caret = selectedRange().location
        let anchor = slash.anchor
        slash.close()
        if anchor < caret { replace(NSRange(location: anchor, length: caret - anchor), with: NSAttributedString(), caret: anchor) }
        switch item.action {
        case .kind(let kind):
            switch kind {
            case .table: replaceEmptyOrInsert([Block(.table(Array(repeating: Array(repeating: InlineText(), count: 3), count: 3)))])
            case .divider: replaceEmptyOrInsert([Block(.divider)])
            default: turnSelection(into: kind)
            }
        case .image:
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.image]
            panel.allowsMultipleSelection = true
            guard panel.runModal() == .OK else { return }
            replaceEmptyOrInsert(panel.urls.compactMap(fileBlock))
        case .pdf:
            let blocks = PDFFile.pick().compactMap(fileBlock)
            if !blocks.isEmpty { replaceEmptyOrInsert(blocks) }
        case .page:
            guard let page = newChildPage() else { return }
            replaceEmptyOrInsert([Block(.page(page.link), InlineText(plain: page.title))])
        }
        window?.makeFirstResponder(self)
    }
}
