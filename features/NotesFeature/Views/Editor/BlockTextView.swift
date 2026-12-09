import AppKit

@MainActor
final class BlockTextView: NSTextView {
    var render: Render
    var onChange: () -> Void = {}
    var onOpenPDF: (URL, String) -> Void = { _, _ in }
    var onOpenPage: (String) -> Void = { _ in }
    var importFile: (URL) -> String? = { _ in nil }
    var importPNG: (Data) -> String? = { _ in nil }
    var newChildPage: () -> (link: String, title: String)? = { nil }
    let slash = SlashMenu()
    let bar = FormatBar()
    let handle = BlockHandle()
    let tableButtons = TableButtons()
    let indicator = NSView()
    var dragSource: NSRange?
    nonisolated(unsafe) private var scrollObserver: NSObjectProtocol?

    init(render: Render) {
        self.render = render
        let storage = NSTextStorage()
        let layout = BlockLayout()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 600, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        super.init(frame: NSRect(x: 0, y: 0, width: 600, height: 400), textContainer: container)
        isRichText = true
        importsGraphics = false
        allowsUndo = true
        usesFindBar = true
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticLinkDetectionEnabled = false
        smartInsertDeleteEnabled = false
        drawsBackground = false
        isVerticallyResizable = true
        autoresizingMask = [.width]
        textContainerInset = NSSize(width: Metrics.gutter, height: 18)
        registerForDraggedTypes([.noteBlockDrag, .fileURL])
        indicator.wantsLayer = true
        indicator.isHidden = true
        addSubview(indicator)
        handle.isHidden = true
        addSubview(handle)
        tableButtons.install(in: self)
        paint(render.style)
        tableButtons.onRow = { [weak self] location in self?.addRow(at: location) }
        tableButtons.onColumn = { [weak self] location in self?.addColumn(at: location) }
        handle.onAdd = { [weak self] in self?.addBelowHovered() }
        handle.onDrag = { [weak self] event in self?.dragHovered(event) }
        slash.onChoose = { [weak self] item in self?.choose(item) }
        slash.onCancelAutoInsert = { [weak self] at in self?.removeAutoSlash(at: at) }
        bar.onMark = { [weak self] mark in self?.toggle(mark) }
        bar.onLink = { [weak self] in self?.editLink() }
        bar.onTurn = { [weak self] kind in self?.turnSelection(into: kind) }
    }

    required init?(coder: NSCoder) { nil }

    deinit {
        if let scrollObserver { NotificationCenter.default.removeObserver(scrollObserver) }
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        if let scrollObserver { NotificationCenter.default.removeObserver(scrollObserver); self.scrollObserver = nil }
        guard let clip = enclosingScrollView?.contentView else { return }
        clip.postsBoundsChangedNotifications = true
        scrollObserver = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismissPanels() }
        }
    }

    func applyStyle(_ style: NoteStyle) {
        guard render.style != style else { return }
        render.style = style
        paint(style)
        let sel = selectedRange()
        let scrollOrigin = enclosingScrollView?.contentView.bounds.origin
        let current = blocks
        textStorage?.setAttributedString(render.string(current))
        let clampedLoc = min(sel.location, ns.length)
        let clampedLen = min(sel.length, max(0, ns.length - clampedLoc))
        setSelectedRange(NSRange(location: clampedLoc, length: clampedLen))
        if let scrollOrigin, let scroll = enclosingScrollView {
            scroll.contentView.scroll(to: scrollOrigin)
            scroll.reflectScrolledClipView(scroll.contentView)
        }
        needsDisplay = true
    }

    func dismissPanels() {
        slash.close()
        bar.hide()
    }

    private func paint(_ style: NoteStyle) {
        (layoutManager as? BlockLayout)?.style = style
        insertionPointColor = style.accent
        linkTextAttributes = [.foregroundColor: style.ink, .underlineStyle: NSUnderlineStyle.single.rawValue,
                              .underlineColor: style.ink.withAlphaComponent(0.35), .cursor: NSCursor.pointingHand]
        selectedTextAttributes = [.backgroundColor: style.accent.withAlphaComponent(0.22)]
        indicator.layer?.backgroundColor = style.accent.cgColor
        slash.applyStyle(style)
        bar.applyStyle(style)
        handle.style = style
        tableButtons.applyStyle(style)
    }

    private func removeAutoSlash(at location: Int) {
        guard location < ns.length, ns.character(at: location) == 47 else { return }
        let caret = selectedRange().location
        let end = min(max(caret, location + 1), ns.length)
        if paragraph(at: location).location == paragraph(at: max(end - 1, location)).location {
            replace(NSRange(location: location, length: end - location), with: NSAttributedString(), caret: location)
        }
    }

    func load(_ blocks: [Block]) {
        textStorage?.setAttributedString(render.string(blocks))
        undoManager?.removeAllActions()
        setSelectedRange(NSRange(location: 0, length: 0))
    }

    var blocks: [Block] { Render.collect(textStorage ?? NSTextStorage()) }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        let inset = max(Metrics.gutter, ((newSize.width - 760) / 2).rounded())
        if textContainerInset.width != inset { textContainerInset = NSSize(width: inset, height: 18) }
    }

    var ns: NSString { (textStorage?.string ?? "") as NSString }

    func paragraph(at location: Int) -> NSRange {
        ns.paragraphRange(for: NSRange(location: min(location, ns.length), length: 0))
    }

    func content(_ paragraph: NSRange) -> NSRange {
        var r = paragraph
        if r.length > 0, ns.character(at: NSMaxRange(r) - 1) == 10 { r.length -= 1 }
        return r
    }

    func info(at location: Int) -> BlockInfo? {
        guard let storage = textStorage, storage.length > 0 else { return nil }
        let p = paragraph(at: location)
        guard p.length > 0 else { return nil }
        return storage.attribute(.noteBlock, at: p.location, effectiveRange: nil) as? BlockInfo
    }

    func blockRange(at location: Int) -> NSRange {
        let p = paragraph(at: location)
        guard let storage = textStorage, let info = info(at: location), info.kind.isMultiParagraph else { return p }
        var range = NSRange()
        _ = storage.attribute(.noteBlock, at: p.location, longestEffectiveRange: &range, in: NSRange(location: 0, length: storage.length))
        return ns.paragraphRange(for: range)
    }

    func subtree(at location: Int) -> NSRange {
        let block = blockRange(at: location)
        guard let depth = info(at: location)?.depth else { return block }
        var end = NSMaxRange(block)
        while end < ns.length, let next = info(at: end), next.depth > depth { end = NSMaxRange(blockRange(at: end)) }
        return NSRange(location: block.location, length: end - block.location)
    }

    func replace(_ range: NSRange, with string: NSAttributedString, caret: Int? = nil) {
        guard let storage = textStorage, shouldChangeText(in: range, replacementString: string.string) else { return }
        storage.replaceCharacters(in: range, with: string)
        didChangeText()
        if let caret { setSelectedRange(NSRange(location: min(caret, storage.length), length: 0)) }
    }

    func restyle(_ source: NSAttributedString, _ info: BlockInfo) -> NSMutableAttributedString {
        let out = NSMutableAttributedString(attributedString: source)
        let base = render.attributes(info)
        if info.kind.isCode {
            out.setAttributes(base, range: NSRange(location: 0, length: out.length))
            return out
        }
        out.enumerateAttributes(in: NSRange(location: 0, length: out.length)) { attrs, range, _ in
            var a = base
            a[.link] = attrs[.link]
            a[.attachment] = attrs[.attachment]
            if let style = attrs[.paragraphStyle] as? NSParagraphStyle, !style.textBlocks.isEmpty, case .table = info.kind { a[.paragraphStyle] = style }
            render.apply(marks(attrs[.noteMarks]), to: &a)
            if info.kind == .todo(true) { a[.foregroundColor] = render.style.faint; a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            out.setAttributes(a, range: range)
        }
        return out
    }

    func newline(_ info: BlockInfo) -> NSAttributedString { NSAttributedString(string: "\n", attributes: render.attributes(info)) }

    func retype(_ paragraph: NSRange, to info: BlockInfo, caret: Int? = nil) {
        let body = textStorage!.attributedSubstring(from: content(paragraph))
        let out = restyle(body, info)
        out.append(newline(info))
        replace(paragraph, with: out, caret: caret)
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        guard let storage = textStorage else { return }
        let sel = selectedRange()
        if sel.length == 0 {
            let p = paragraph(at: sel.location)
            var attrs: [NSAttributedString.Key: Any]
            if sel.location >= storage.length || p.length == 0 {
                attrs = render.attributes(BlockInfo(.paragraph, depth: 0))
            } else if sel.location > p.location {
                attrs = storage.attributes(at: sel.location - 1, effectiveRange: nil)
            } else {
                attrs = storage.attributes(at: p.location, effectiveRange: nil)
                if let info = attrs[.noteBlock] as? BlockInfo, !info.kind.isMultiParagraph { attrs = render.attributes(info) } else { render.apply([], to: &attrs) }
            }
            attrs[.attachment] = nil
            attrs[.link] = nil
            typingAttributes = attrs
        }
        if !stillSelecting { bar.update(for: self) }
        slash.track(self)
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        let text = (string as? NSAttributedString)?.string ?? (string as? String) ?? ""
        let sel = replacementRange.location == NSNotFound ? selectedRange() : replacementRange
        if spansParagraphs(sel) { replaceAcross(sel, with: text); return }
        if sel.length == 0, let info = info(at: sel.location), info.kind.isAttachment {
            insertBlocks([Block(.paragraph, InlineText(plain: text))], after: sel.location, caretInFirst: true)
            setSelectedRange(NSRange(location: selectedRange().location + (text as NSString).length, length: 0))
            return
        }
        super.insertText(string, replacementRange: replacementRange)
        guard (text as NSString).length == 1 else { return }
        afterTyping(text)
    }

    func spansParagraphs(_ sel: NSRange) -> Bool {
        guard sel.length > 0 else { return false }
        return paragraph(at: sel.location).location != paragraph(at: NSMaxRange(sel) - 1).location
    }

    func replaceAcross(_ sel: NSRange, with text: String) {
        guard let storage = textStorage else { return }
        let first = paragraph(at: sel.location), last = paragraph(at: NSMaxRange(sel) - 1)
        let lastContent = content(last)
        let info = info(at: sel.location) ?? BlockInfo(.paragraph, depth: 0)
        let out = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: NSRange(location: first.location, length: sel.location - first.location)))
        out.append(NSAttributedString(string: text, attributes: typingAttributes))
        let tailStart = min(NSMaxRange(sel), NSMaxRange(lastContent))
        out.append(restyle(storage.attributedSubstring(from: NSRange(location: tailStart, length: NSMaxRange(lastContent) - tailStart)), info))
        let whole = NSRange(location: first.location, length: NSMaxRange(last) - first.location)
        let body = restyle(out, info.kind.isAttachment ? info.with(kind: .paragraph) : info)
        body.append(newline(info.kind.isAttachment ? info.with(kind: .paragraph) : info))
        breakUndoCoalescing()
        replace(whole, with: body, caret: sel.location + (text as NSString).length)
    }

    private func afterTyping(_ typed: String) {
        let caret = selectedRange().location
        let p = paragraph(at: caret)
        guard let info = info(at: caret) else { return }
        let head = ns.substring(with: NSRange(location: p.location, length: caret - p.location))
        if typed == "/" {
            let before = head.dropLast()
            if !info.kind.isCode, before.isEmpty || before.last?.isWhitespace == true {
                slash.open(at: caret - 1, in: self)
            }
            return
        }
        if info.kind.hasText, !info.kind.isMultiParagraph, " `-".contains(typed), let kind = Shortcuts.block(head), kind != info.kind {
            breakUndoCoalescing()
            let rest = NSRange(location: caret, length: NSMaxRange(content(p)) - caret)
            let body = restyle(textStorage!.attributedSubstring(from: rest), info.with(kind: kind))
            if kind.isAttachment || kind == .code("") {
                let block = Block(kind, InlineText(plain: body.string))
                let out = render.paragraph(block, info: BlockInfo(kind, depth: info.depth))
                let mutable = NSMutableAttributedString(attributedString: out)
                if kind.isAttachment { mutable.append(render.paragraph(Block(.paragraph), info: BlockInfo(.paragraph, depth: info.depth))) }
                replace(p, with: mutable, caret: kind.isAttachment ? p.location + 2 : p.location)
            } else {
                body.append(newline(info.with(kind: kind)))
                replace(p, with: body, caret: p.location)
            }
            return
        }
        if "*_`~".contains(typed), !info.kind.isCode, let hit = Shortcuts.inline(head, caret: (head as NSString).length) {
            let whole = NSRange(location: p.location + hit.whole.location, length: hit.whole.length)
            let inner = textStorage!.attributedSubstring(from: NSRange(location: p.location + hit.inner.location, length: hit.inner.length))
            let out = NSMutableAttributedString(attributedString: inner)
            out.enumerateAttributes(in: NSRange(location: 0, length: out.length)) { attrs, r, _ in
                var a = attrs
                render.apply(marks(attrs[.noteMarks]).union([hit.mark]), to: &a)
                out.setAttributes(a, range: r)
            }
            breakUndoCoalescing()
            replace(whole, with: out, caret: whole.location + out.length)
            var attrs = typingAttributes
            render.apply(marks(attrs[.noteMarks]).subtracting([hit.mark]), to: &attrs)
            typingAttributes = attrs
        }
    }

    override func doCommand(by selector: Selector) {
        if slash.isOpen, slash.handle(selector) { return }
        let sel = selectedRange()
        let info = info(at: sel.location)
        switch selector {
        case #selector(insertNewline(_:)):
            if NSApp.currentEvent?.modifierFlags.contains(.shift) == true { insertText("\u{2028}", replacementRange: sel); return }
            if case .code = info?.kind { insertText("\n", replacementRange: sel); return }
            if case .table = info?.kind { insertText("\u{2028}", replacementRange: sel); return }
            if info == nil { insertText("\n", replacementRange: sel); return }
            splitBlock()
        case #selector(insertLineBreak(_:)), #selector(insertNewlineIgnoringFieldEditor(_:)):
            insertText("\u{2028}", replacementRange: sel)
        case #selector(deleteBackward(_:)):
            if spansParagraphs(sel) { replaceAcross(sel, with: ""); return }
            if sel.length == 0, backspaceAtStart(sel.location) { return }
            super.doCommand(by: selector)
        case #selector(deleteForward(_:)):
            if spansParagraphs(sel) { replaceAcross(sel, with: ""); return }
            let p = paragraph(at: sel.location)
            if sel.length == 0, sel.location == NSMaxRange(content(p)), NSMaxRange(p) < ns.length {
                setSelectedRange(NSRange(location: NSMaxRange(p), length: 0))
                if !backspaceAtStart(NSMaxRange(p)) { setSelectedRange(sel) }
                return
            }
            super.doCommand(by: selector)
        case #selector(insertTab(_:)):
            if case .table = info?.kind { moveCell(forward: true) } else if case .code = info?.kind { insertText("    ", replacementRange: sel) } else { indent(by: 1) }
        case #selector(insertBacktab(_:)):
            if case .table = info?.kind { moveCell(forward: false) } else { indent(by: -1) }
        case #selector(cancelOperation(_:)):
            if bar.isVisible { bar.hide() } else { super.doCommand(by: selector) }
        default:
            super.doCommand(by: selector)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self else { return super.performKeyEquivalent(with: event) }
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        switch (flags, key) {
        case ([.command], "b"): toggle(.bold)
        case ([.command], "i"): toggle(.italic)
        case ([.command], "u"): toggle(.underline)
        case ([.command], "e"): toggle(.code)
        case ([.command, .shift], "s"), ([.command, .shift], "x"): toggle(.strike)
        case ([.command], "k"): editLink()
        case ([.command, .option], "0"): turnSelection(into: .paragraph)
        case ([.command, .option], "1"), ([.command, .option], "2"), ([.command, .option], "3"): turnSelection(into: .heading(Int(key)!))
        case ([.command], "\r"): exitBlock()
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    override func didChangeText() {
        super.didChangeText()
        onChange()
    }

    override func clicked(onLink link: Any, at charIndex: Int) {
        let text = (link as? URL)?.absoluteString ?? "\(link)"
        if text.hasPrefix("notepage:") { onOpenPage(String(text.dropFirst(9))); return }
        if let url = URL(string: text), url.scheme != nil { NSWorkspace.shared.open(url) }
    }

    override func dragSelection(with event: NSEvent, offset mouseOffset: NSSize, slideBack: Bool) -> Bool { false }
}

extension NSPasteboard.PasteboardType {
    static let noteBlockDrag = NSPasteboard.PasteboardType("com.mycalendar.note-block")
}
