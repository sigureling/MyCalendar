import AppKit

@MainActor
struct Render {
    var style: NoteStyle
    let resolve: (String) -> URL

    func string(_ blocks: [Block], depth: Int = 0) -> NSMutableAttributedString {
        let out = NSMutableAttributedString()
        append(blocks, depth: depth, to: out)
        if out.length == 0 { out.append(paragraph(Block(.paragraph), info: BlockInfo(.paragraph, depth: depth))) }
        return out
    }

    private func append(_ blocks: [Block], depth: Int, to out: NSMutableAttributedString) {
        for block in blocks {
            if case .toggle(false) = block.kind {
                out.append(paragraph(block, info: BlockInfo(block.kind, depth: depth, hidden: block.children)))
                continue
            }
            out.append(paragraph(block, info: BlockInfo(block.kind, depth: depth)))
            append(block.children, depth: depth + 1, to: out)
        }
    }

    func paragraph(_ block: Block, info: BlockInfo) -> NSAttributedString {
        let attrs = attributes(info)
        switch block.kind {
        case .table(let rows): return table(rows, info: info)
        case .divider, .image, .pdf:
            let s = NSMutableAttributedString(attachment: Attachments.make(block.kind, name: block.text.plain, style: style, resolve: resolve))
            s.addAttributes(attrs, range: NSRange(location: 0, length: s.length))
            s.append(NSAttributedString(string: "\n", attributes: attrs))
            return s
        case .code:
            return NSAttributedString(string: block.text.plain + "\n", attributes: attrs)
        default:
            let s = inline(block.text, base: attrs, done: block.kind == .todo(true))
            if case .page(let link) = block.kind {
                s.addAttribute(.link, value: "notepage:" + link, range: NSRange(location: 0, length: s.length))
            }
            s.append(NSAttributedString(string: "\n", attributes: attrs))
            return s
        }
    }

    func inline(_ text: InlineText, base: [NSAttributedString.Key: Any], done: Bool = false) -> NSMutableAttributedString {
        let out = NSMutableAttributedString()
        for run in text.runs {
            var a = base
            apply(run.marks, to: &a)
            if let link = run.link { a[.link] = link }
            if done { a[.foregroundColor] = style.faint; a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            out.append(NSAttributedString(string: run.text, attributes: a))
        }
        return out
    }

    func apply(_ marks: Set<Mark>, to a: inout [NSAttributedString.Key: Any]) {
        let base = baseFont(a)
        a[.noteMarks] = encode(marks)
        a[.underlineStyle] = marks.contains(.underline) ? NSUnderlineStyle.single.rawValue : nil
        a[.strikethroughStyle] = marks.contains(.strike) ? NSUnderlineStyle.single.rawValue : nil
        a[.backgroundColor] = marks.contains(.code) ? style.codeWash : nil
        if marks.contains(.code) { a[.font] = NSFont.monospacedSystemFont(ofSize: base.pointSize * 0.9, weight: .regular); return }
        var traits = base.fontDescriptor.symbolicTraits
        if marks.contains(.bold) { traits.insert(.bold) }
        if marks.contains(.italic) { traits.insert(.italic) }
        a[.font] = NSFont(descriptor: base.fontDescriptor.withSymbolicTraits(traits), size: base.pointSize) ?? base
    }

    func baseFont(_ a: [NSAttributedString.Key: Any]) -> NSFont {
        if ((a[.paragraphStyle] as? NSParagraphStyle)?.textBlocks.first as? NSTextTableBlock)?.startingRow == 0 { return header }
        guard let info = a[.noteBlock] as? BlockInfo else { return body }
        return font(for: info.kind)
    }

    var header: NSFont { style.font(size: Metrics.bodySize - 1, weight: .semibold) }

    var body: NSFont { style.font(size: Metrics.bodySize) }

    func font(for kind: Kind) -> NSFont {
        switch kind {
        case .heading(let level): style.font(size: [30, 23, 19][level - 1], weight: style.borderWidth > 1 ? .heavy : .semibold)
        case .code: .monospacedSystemFont(ofSize: 13, weight: .regular)
        case .quote: style.font(size: Metrics.bodySize + 1)
        case .page: style.font(size: Metrics.bodySize, weight: .medium)
        default: body
        }
    }

    func attributes(_ info: BlockInfo) -> [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        let lead = CGFloat(info.depth) * Metrics.indent + (marker(info.kind) ? Metrics.indent : 0)
        p.firstLineHeadIndent = lead
        p.headIndent = lead
        p.lineSpacing = 3
        p.paragraphSpacing = 2
        p.paragraphSpacingBefore = 4
        let font = font(for: info.kind)
        switch info.kind {
        case .heading(let level):
            p.paragraphSpacingBefore = [22, 16, 10][level - 1]
        case .code:
            p.firstLineHeadIndent = lead + 14; p.headIndent = lead + 14; p.tailIndent = -14; p.lineSpacing = 2
        case .callout:
            p.firstLineHeadIndent = lead + 40; p.headIndent = lead + 40; p.tailIndent = -14
            p.paragraphSpacingBefore = 12; p.paragraphSpacing = 12
        case .quote:
            p.firstLineHeadIndent = lead + 16; p.headIndent = lead + 16
        case .page:
            p.firstLineHeadIndent = lead + 24; p.headIndent = lead + 24
        case .divider: p.paragraphSpacingBefore = 6; p.paragraphSpacing = 6
        default: break
        }
        return [.font: font, .foregroundColor: style.ink, .paragraphStyle: p, .noteBlock: info]
    }

    func marker(_ kind: Kind) -> Bool {
        switch kind {
        case .bullet, .numbered, .todo, .toggle: true
        default: false
        }
    }

    private func table(_ rows: [[InlineText]], info: BlockInfo) -> NSAttributedString {
        let table = NSTextTable()
        let columns = max(rows.map(\.count).max() ?? 1, 1)
        table.numberOfColumns = columns
        table.layoutAlgorithm = .automaticLayoutAlgorithm
        table.collapsesBorders = true
        table.setContentWidth(100, type: .percentageValueType)
        let out = NSMutableAttributedString()
        for (r, row) in rows.enumerated() {
            for c in 0..<columns {
                let cell = NSTextTableBlock(table: table, startingRow: r, rowSpan: 1, startingColumn: c, columnSpan: 1)
                cell.setWidth(style.borderWidth > 1 ? 1 : 0.5, type: .absoluteValueType, for: .border)
                cell.setBorderColor(style.line)
                cell.setWidth(7, type: .absoluteValueType, for: .padding)
                if r == 0 { cell.backgroundColor = style.wash }
                let p = NSMutableParagraphStyle()
                p.textBlocks = [cell]
                let lead = CGFloat(info.depth) * Metrics.indent
                p.firstLineHeadIndent = lead; p.headIndent = lead
                var attrs = attributes(info)
                attrs[.paragraphStyle] = p
                if r == 0 { attrs[.font] = header }
                let text = c < row.count ? row[c] : InlineText()
                let s = inline(text, base: attrs)
                s.append(NSAttributedString(string: "\n", attributes: attrs))
                out.append(s)
            }
        }
        return out
    }

    static func collect(_ storage: NSAttributedString) -> [Block] {
        var flat: [(info: BlockInfo, block: Block)] = []
        let ns = storage.string as NSString
        var cells: [(row: Int, column: Int, text: InlineText)] = []
        var location = 0
        func flushTable() {
            guard !cells.isEmpty, let last = flat.indices.last else { return }
            let rowsCount = (cells.map(\.row).max() ?? 0) + 1, columns = (cells.map(\.column).max() ?? 0) + 1
            var grid = Array(repeating: Array(repeating: InlineText(), count: columns), count: rowsCount)
            for cell in cells { grid[cell.row][cell.column] = cell.text }
            flat[last].block.kind = .table(grid)
            cells = []
        }
        while location < ns.length {
            let range = ns.paragraphRange(for: NSRange(location: location, length: 0))
            location = NSMaxRange(range)
            var content = range
            if content.length > 0, ns.character(at: NSMaxRange(content) - 1) == 10 { content.length -= 1 }
            guard let info = storage.attribute(.noteBlock, at: range.location, effectiveRange: nil) as? BlockInfo else { continue }
            let text = runs(storage, content)
            if let previous = flat.last, previous.info.id == info.id, info.kind.isMultiParagraph {
                if case .table = info.kind, let cell = tableCell(storage, at: range.location) {
                    cells.append((cell.startingRow, cell.startingColumn, text))
                } else if case .code = info.kind {
                    flat[flat.count - 1].block.text = InlineText(plain: previous.block.text.plain + "\n" + text.plain)
                }
                continue
            }
            flushTable()
            var block = Block(info.kind, text, children: info.hidden)
            switch info.kind {
            case .table:
                if let cell = tableCell(storage, at: range.location) {
                    cells.append((cell.startingRow, cell.startingColumn, text))
                }
                block.text = InlineText()
            case .code: block.text = InlineText(plain: text.plain)
            case .divider, .image: block.text = InlineText()
            case .pdf: block.text = InlineText(plain: ((storage.attribute(.attachment, at: range.location, effectiveRange: nil) as? NSTextAttachment)?.attachmentCell as? PDFCardCell)?.name ?? "")
            default: break
            }
            flat.append((info, block))
        }
        flushTable()
        return nest(flat[...])
    }

    static func tableCell(_ storage: NSAttributedString, at location: Int) -> NSTextTableBlock? {
        (storage.attribute(.paragraphStyle, at: location, effectiveRange: nil) as? NSParagraphStyle)?.textBlocks.first as? NSTextTableBlock
    }

    private static func nest(_ flat: ArraySlice<(info: BlockInfo, block: Block)>) -> [Block] {
        var out: [Block] = []
        var i = flat.startIndex
        while i < flat.endIndex {
            var block = flat[i].block
            var j = i + 1
            while j < flat.endIndex, flat[j].info.depth > flat[i].info.depth { j += 1 }
            if j > i + 1 { block.children = nest(flat[(i + 1)..<j]) + block.children }
            out.append(block)
            i = j
        }
        return out
    }

    private static func runs(_ storage: NSAttributedString, _ range: NSRange) -> InlineText {
        var runs: [Run] = []
        storage.enumerateAttributes(in: range) { attrs, r, _ in
            var link = attrs[.link].map { ($0 as? URL)?.absoluteString ?? "\($0)" }
            if link?.hasPrefix("notepage:") == true { link = nil }
            runs.append(Run((storage.string as NSString).substring(with: r), marks: marks(attrs[.noteMarks]), link: link))
        }
        return InlineText(runs)
    }
}
