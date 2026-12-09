import AppKit

extension BlockTextView {
    func splitBlock() {
        var sel = selectedRange()
        if sel.length > 0 { replaceAcross(sel, with: ""); sel = NSRange(location: selectedRange().location, length: 0) }
        let p = paragraph(at: sel.location), body = content(p)
        guard let info = info(at: sel.location), let storage = textStorage else { return }
        breakUndoCoalescing()
        if body.length == 0, info.kind != .paragraph || info.depth > 0 {
            let outdent = info.kind == .paragraph || info.kind.isList && info.depth > 0
            retype(p, to: outdent ? info.with(depth: info.depth - 1) : info.with(kind: .paragraph), caret: p.location)
            return
        }
        if info.kind.isAttachment {
            insertBlocks([Block(.paragraph)], after: p.location, caretInFirst: true)
            return
        }
        let child: BlockInfo
        if case .toggle(true) = info.kind { child = BlockInfo(.paragraph, depth: info.depth + 1) } else { child = BlockInfo(info.continuation, depth: info.depth) }
        if sel.location == p.location, body.length > 0 {
            let above = BlockInfo(info.kind.isList ? info.continuation : .paragraph, depth: info.depth)
            replace(NSRange(location: p.location, length: 0), with: newline(above), caret: p.location + 1)
            return
        }
        let tail = NSRange(location: sel.location, length: NSMaxRange(body) - sel.location)
        let out = NSMutableAttributedString(attributedString: newline(info))
        out.append(restyle(storage.attributedSubstring(from: tail), child))
        out.append(newline(child))
        replace(NSRange(location: sel.location, length: NSMaxRange(p) - sel.location), with: out, caret: sel.location + 1)
    }

    func backspaceAtStart(_ location: Int) -> Bool {
        let p = paragraph(at: location)
        guard location == p.location, let info = info(at: location), let storage = textStorage else {
            if let info = info(at: location), info.kind.isAttachment, location > 0, ns.character(at: location - 1) == 0xFFFC {
                breakUndoCoalescing()
                replace(paragraph(at: location), with: render.paragraph(Block(.paragraph), info: BlockInfo(.paragraph, depth: info.depth)), caret: paragraph(at: location).location)
                return true
            }
            return false
        }
        breakUndoCoalescing()
        switch info.kind {
        case .table:
            deleteRowIfEmpty(at: location)
            return true
        case .code:
            let block = blockRange(at: location)
            if block.location != p.location { return false }
            if content(block).length == 0 || ns.substring(with: block).trimmingCharacters(in: .newlines).isEmpty { retype(block, to: info.with(kind: .paragraph), caret: block.location) }
            return true
        case .paragraph:
            if info.depth > 0 { retype(p, to: info.with(depth: info.depth - 1), caret: p.location); return true }
        default:
            retype(p, to: info.with(kind: .paragraph), caret: p.location)
            return true
        }
        guard p.location > 0 else { return true }
        let previous = paragraph(at: p.location - 1)
        guard let before = self.info(at: previous.location) else { return false }
        if before.kind.isAttachment {
            replace(previous, with: NSAttributedString(), caret: previous.location)
            return true
        }
        if before.kind.isMultiParagraph {
            setSelectedRange(NSRange(location: NSMaxRange(content(previous)), length: 0))
            return true
        }
        let joined = NSRange(location: NSMaxRange(content(previous)), length: NSMaxRange(p) - NSMaxRange(content(previous)))
        let out = restyle(storage.attributedSubstring(from: content(p)), before)
        out.append(newline(before))
        replace(joined, with: out, caret: joined.location)
        return true
    }

    func indent(by step: Int) {
        let sel = selectedRange()
        let start = paragraph(at: sel.location).location
        let end = max(NSMaxRange(sel), start + 1)
        guard let first = info(at: start) else { return }
        let limit = start == 0 ? 0 : (info(at: start - 1)?.depth ?? 0) + 1
        if step > 0, first.depth + 1 > limit { return }
        if step < 0, first.depth == 0 { return }
        breakUndoCoalescing()
        let range = NSRange(location: start, length: NSMaxRange(subtree(at: paragraph(at: max(end - 1, start)).location)) - start)
        replace(range, with: shifted(range, by: step))
        setSelectedRange(sel)
    }

    func toggle(_ mark: Mark) {
        let sel = selectedRange()
        guard let storage = textStorage else { return }
        if sel.length == 0 {
            guard info(at: sel.location)?.kind.isCode != true else { return }
            var attrs = typingAttributes
            let current = marks(attrs[.noteMarks])
            render.apply(current.contains(mark) ? current.subtracting([mark]) : current.union([mark]), to: &attrs)
            typingAttributes = attrs
            return
        }
        var all = true
        storage.enumerateAttribute(.noteMarks, in: sel) { value, _, _ in if !marks(value).contains(mark) { all = false } }
        let out = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: sel))
        out.enumerateAttributes(in: NSRange(location: 0, length: out.length)) { attrs, r, _ in
            guard (attrs[.noteBlock] as? BlockInfo)?.kind.isCode != true, attrs[.attachment] == nil else { return }
            var a = attrs
            let current = marks(attrs[.noteMarks])
            render.apply(all ? current.subtracting([mark]) : current.union([mark]), to: &a)
            out.setAttributes(a, range: r)
        }
        breakUndoCoalescing()
        replace(sel, with: out)
        setSelectedRange(sel)
        bar.update(for: self)
    }

    func editLink() {
        let sel = selectedRange()
        guard sel.length > 0, let storage = textStorage else { return }
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.stringValue = (storage.attribute(.link, at: sel.location, effectiveRange: nil)).map { ($0 as? URL)?.absoluteString ?? "\($0)" } ?? ""
        field.placeholderString = "https://"
        let alert = NSAlert()
        alert.messageText = "链接"
        alert.accessoryView = field
        alert.addButton(withTitle: "好")
        alert.addButton(withTitle: "取消")
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let value = field.stringValue.trimmingCharacters(in: .whitespaces)
        let out = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: sel))
        let whole = NSRange(location: 0, length: out.length)
        if value.isEmpty { out.removeAttribute(.link, range: whole) } else { out.addAttribute(.link, value: value, range: whole) }
        breakUndoCoalescing()
        replace(sel, with: out)
        setSelectedRange(sel)
        bar.update(for: self)
    }

    func turnSelection(into kind: Kind) {
        let sel = selectedRange()
        var cursor = paragraph(at: sel.location).location
        let stop = NSMaxRange(paragraph(at: max(NSMaxRange(sel) - (sel.length > 0 ? 1 : 0), sel.location)))
        breakUndoCoalescing()
        undoManager?.beginUndoGrouping()
        var end = stop
        while cursor < end, let info = info(at: cursor) {
            let p = paragraph(at: cursor)
            guard info.kind.hasText, !info.kind.isMultiParagraph else { cursor = NSMaxRange(p); continue }
            let next = info.with(kind: kind, hidden: [])
            let body = restyle(textStorage!.attributedSubstring(from: content(p)), next)
            body.append(newline(next))
            replace(p, with: body)
            end += body.length - p.length
            cursor = p.location + body.length
        }
        undoManager?.endUndoGrouping()
        setSelectedRange(NSRange(location: min(sel.location, ns.length), length: min(sel.length, max(ns.length - sel.location, 0))))
    }

    func exitBlock() {
        let location = selectedRange().location
        guard let info = info(at: location) else { return }
        insertBlocks([Block(.paragraph)], after: location, caretInFirst: true, depth: info.depth)
    }

    func insertBlocks(_ blocks: [Block], after location: Int, caretInFirst: Bool, depth: Int? = nil) {
        let target = NSMaxRange(subtree(at: location))
        let out = render.string(blocks, depth: depth ?? info(at: location)?.depth ?? 0)
        breakUndoCoalescing()
        replace(NSRange(location: target, length: 0), with: out, caret: caretInFirst ? target : target + out.length)
        if caretInFirst, let first = blocks.first, case .table = first.kind { setSelectedRange(NSRange(location: target, length: 0)) }
    }

    func replaceEmptyOrInsert(_ blocks: [Block]) {
        let location = selectedRange().location
        let p = paragraph(at: location)
        guard let info = info(at: location) else { return }
        if content(p).length == 0, info.kind == .paragraph || info.kind.hasText && !info.kind.isMultiParagraph {
            let out = render.string(blocks, depth: info.depth)
            breakUndoCoalescing()
            let caretAtStart = blocks.first.map { !$0.kind.isAttachment } ?? true
            replace(p, with: out, caret: caretAtStart ? p.location : p.location + out.length)
            if !caretAtStart { appendTrailingParagraphIfNeeded(depth: info.depth) }
        } else {
            insertBlocks(blocks, after: location, caretInFirst: blocks.first.map { !$0.kind.isAttachment } ?? true)
            if blocks.last?.kind.isAttachment == true { appendTrailingParagraphIfNeeded(depth: info.depth) }
        }
    }

    func appendTrailingParagraphIfNeeded(depth: Int) {
        let location = selectedRange().location
        if location < ns.length, info(at: location)?.kind.isAttachment == false { return }
        replace(NSRange(location: location, length: 0), with: render.paragraph(Block(.paragraph), info: BlockInfo(.paragraph, depth: depth)), caret: location)
    }

    func toggleMarker(at location: Int) {
        let p = paragraph(at: location)
        guard let info = info(at: location), let storage = textStorage else { return }
        breakUndoCoalescing()
        switch info.kind {
        case .todo(let done):
            retype(p, to: info.with(kind: .todo(!done)))
        case .toggle(true):
            let sub = subtree(at: location)
            let kids = NSRange(location: NSMaxRange(p), length: NSMaxRange(sub) - NSMaxRange(p))
            let hidden = Render.collect(storage.attributedSubstring(from: kids))
            let closed = info.with(kind: .toggle(open: false), hidden: hidden)
            let body = restyle(storage.attributedSubstring(from: content(p)), closed)
            body.append(newline(closed))
            replace(sub, with: body)
        case .toggle(false):
            let opened = info.with(kind: .toggle(open: true), hidden: [])
            let body = restyle(storage.attributedSubstring(from: content(p)), opened)
            body.append(newline(opened))
            if !info.hidden.isEmpty { body.append(render.string(info.hidden, depth: info.depth + 1)) }
            replace(p, with: body)
        default: break
        }
    }

    func tableRows(at location: Int) -> (range: NSRange, info: BlockInfo, rows: [[InlineText]])? {
        guard let info = info(at: location), case .table = info.kind, let storage = textStorage else { return nil }
        let range = blockRange(at: location)
        guard case .table(let rows) = Render.collect(storage.attributedSubstring(from: range)).first?.kind else { return nil }
        return (range, info, rows)
    }

    func cell(at location: Int) -> (row: Int, column: Int)? {
        guard let storage = textStorage, let block = Render.tableCell(storage, at: paragraph(at: location).location) else { return nil }
        return (block.startingRow, block.startingColumn)
    }

    func rebuildTable(at location: Int, _ change: (inout [[InlineText]]) -> Void, caret: (Int, Int)?) {
        guard let table = tableRows(at: location) else { return }
        var rows = table.rows
        change(&rows)
        breakUndoCoalescing()
        if rows.isEmpty || rows.first?.isEmpty == true {
            replace(table.range, with: render.paragraph(Block(.paragraph), info: BlockInfo(.paragraph, depth: table.info.depth)), caret: table.range.location)
            return
        }
        let info = table.info.with(kind: .table(rows))
        let out = render.paragraph(Block(.table(rows)), info: info)
        replace(table.range, with: out)
        if let (r, c) = caret { focusCell(row: r, column: c, in: NSRange(location: table.range.location, length: out.length)) }
    }

    func focusCell(row: Int, column: Int, in range: NSRange) {
        var cursor = range.location
        while cursor < NSMaxRange(range) {
            let p = paragraph(at: cursor)
            if let c = cell(at: cursor), c.row == row, c.column == column { setSelectedRange(NSRange(location: NSMaxRange(content(p)), length: 0)); return }
            cursor = NSMaxRange(p)
        }
    }

    func moveCell(forward: Bool) {
        let location = selectedRange().location
        guard let table = tableRows(at: location), let here = cell(at: location) else { return }
        let columns = table.rows.first?.count ?? 1
        var index = here.row * columns + here.column + (forward ? 1 : -1)
        if index < 0 { index = 0 }
        if index >= table.rows.count * columns { addRow(at: location); return }
        focusCell(row: index / columns, column: index % columns, in: table.range)
    }

    func addRow(at location: Int) {
        guard let table = tableRows(at: location) else { return }
        let columns = table.rows.first?.count ?? 1
        rebuildTable(at: location, { $0.append(Array(repeating: InlineText(), count: columns)) }, caret: (table.rows.count, 0))
    }

    func addColumn(at location: Int) {
        guard let table = tableRows(at: location) else { return }
        let columns = table.rows.first?.count ?? 0
        rebuildTable(at: location, { rows in for i in rows.indices { rows[i].append(InlineText()) } }, caret: (0, columns))
    }

    func deleteRowIfEmpty(at location: Int) {
        guard let table = tableRows(at: location), let here = cell(at: location) else { return }
        if here.column == 0, table.rows[here.row].allSatisfy({ $0.plain.isEmpty }) {
            rebuildTable(at: location, { $0.remove(at: here.row) }, caret: (max(here.row - 1, 0), 0))
        } else if here.row == 0, table.rows.allSatisfy({ $0[here.column].plain.isEmpty }), here.column > 0 {
            rebuildTable(at: location, { rows in for i in rows.indices { rows[i].remove(at: here.column) } }, caret: (0, here.column - 1))
        } else if here.column > 0 || here.row > 0 {
            moveCell(forward: false)
        }
    }

    private func shifted(_ range: NSRange, by delta: Int) -> NSMutableAttributedString {
        let out = NSMutableAttributedString()
        var cursor = range.location
        while cursor < NSMaxRange(range), let info = info(at: cursor) {
            let block = blockRange(at: cursor)
            let shifted = info.with(depth: max(0, info.depth + delta))
            let body = restyle(textStorage!.attributedSubstring(from: block), shifted)
            if info.kind.isMultiParagraph { body.addAttribute(.noteBlock, value: shifted, range: NSRange(location: 0, length: body.length)) }
            out.append(body)
            cursor = NSMaxRange(block)
        }
        return out
    }

    func moveBlock(_ source: NSRange, to target: Int) {
        guard !(target >= source.location && target <= NSMaxRange(source)), let root = info(at: source.location) else { return }
        let newDepth = target < ns.length ? (info(at: target)?.depth ?? 0) : 0
        let moved = shifted(source, by: newDepth - root.depth)
        breakUndoCoalescing()
        undoManager?.beginUndoGrouping()
        let insertAt = target > source.location ? target - source.length : target
        replace(source, with: NSAttributedString())
        replace(NSRange(location: insertAt, length: 0), with: moved, caret: insertAt)
        undoManager?.endUndoGrouping()
    }
}
