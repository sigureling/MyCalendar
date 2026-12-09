import Foundation

public enum Markdown {
    public static func serialize(_ blocks: [Block]) -> String {
        lines(blocks, indent: "").joined(separator: "\n") + "\n"
    }

    private static func lines(_ blocks: [Block], indent: String) -> [String] {
        var out: [String] = []
        var number = 0
        for (i, block) in blocks.enumerated() {
            if i > 0, !(block.kind.isList && blocks[i - 1].kind.isList) { out.append("") }
            number = block.kind == .numbered ? number + 1 : 0
            out += self.block(block, indent: indent, number: number)
        }
        return out
    }

    private static func block(_ block: Block, indent: String, number: Int) -> [String] {
        let text = Inline.serialize(block.text)
        let head: [String]
        switch block.kind {
        case .paragraph: head = [text.isEmpty ? "<br>" : text.contains(#/^(#|- |\* |\+ |>|\d+\. |---|```|\||<aside>|<details|<br>$)/#) ? "\\" + text : text]
        case .heading(let level): head = [String(repeating: "#", count: level) + " " + text]
        case .bullet: head = ["- " + text]
        case .numbered: head = ["\(number). " + text]
        case .todo(let done): head = [(done ? "- [x] " : "- [ ] ") + text]
        case .quote: head = ["> " + text]
        case .callout(let icon): head = ["<aside>\(icon) \(text)</aside>"]
        case .divider: head = ["---"]
        case .image(let path): head = ["![](\(path))"]
        case .pdf(let path), .page(let path): head = ["[\(text)](\(path))"]
        case .code(let language):
            let body = block.text.plain
            let fence = body.contains("```") ? "````" : "```"
            head = [fence + language] + body.components(separatedBy: "\n") + [fence]
        case .table(let rows):
            let cells = rows.map { "| " + $0.map(Inline.serialize).joined(separator: " | ") + " |" }
            let rule = "|" + String(repeating: " --- |", count: rows.first?.count ?? 0)
            head = Array(cells.prefix(1)) + [rule] + cells.dropFirst()
        case .toggle(let open):
            let inner = lines(block.children, indent: "")
            let body = inner.isEmpty ? [""] : [""] + inner + [""]
            return ([(open ? "<details open>" : "<details>") + "<summary>\(text)</summary>"] + body + ["</details>"]).map { indented($0, indent) }
        }
        let nested = block.children.isEmpty ? [] : lines(block.children, indent: indent + "    ")
        return head.map { indented($0, indent) } + (block.kind.isList || nested.isEmpty ? nested : [""] + nested)
    }

    private static func indented(_ line: String, _ indent: String) -> String { line.isEmpty ? "" : indent + line }

    public static func parse(_ text: String) -> [Block] {
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")[...]
        return blocks(&lines, indent: 0)
    }

    private static func lead(_ line: String) -> Int { line.prefix { $0 == " " }.count }

    private static func blocks(_ lines: inout ArraySlice<String>, indent: Int) -> [Block] {
        var out: [Block] = []
        while let line = lines.first {
            if line.trimmingCharacters(in: .whitespaces).isEmpty { lines.removeFirst(); continue }
            guard lead(line) >= indent else { break }
            let body = String(line.dropFirst(indent))
            if body.trimmingCharacters(in: .whitespaces) == "</details>" { break }
            lines.removeFirst()
            var block = self.block(body, rest: &lines, indent: indent)
            if case .toggle = block.kind {
                block.children = blocks(&lines, indent: indent)
                if lines.first?.trimmingCharacters(in: .whitespaces) == "</details>" { lines.removeFirst() }
            } else {
                block.children = blocks(&lines, indent: indent + 4)
            }
            out.append(block)
        }
        return out
    }

    private static func block(_ body: String, rest lines: inout ArraySlice<String>, indent: Int) -> Block {
        func inline(_ s: some StringProtocol) -> InlineText { Inline.parse(String(s)) }
        if body.hasPrefix("```") {
            let fence = String(body.prefix { $0 == "`" })
            var code: [String] = []
            while let line = lines.popFirst(), line.dropFirst(min(indent, lead(line))) != fence {
                code.append(String(line.dropFirst(min(indent, lead(line)))))
            }
            return Block(.code(String(body.dropFirst(fence.count))), InlineText(plain: code.joined(separator: "\n")))
        }
        if body.hasPrefix("|") {
            var rows = [body]
            while let line = lines.first, lead(line) >= indent, line.dropFirst(indent).hasPrefix("|") { rows.append(String(line.dropFirst(indent))); lines.removeFirst() }
            let cells = rows.filter { !$0.contains(#/^\|(\s*:?-+:?\s*\|)+\s*$/#) }.map(cellsOf)
            return Block(.table(cells.map { $0.map { inline($0) } }))
        }
        if let m = body.wholeMatch(of: #/<details( open)?><summary>(.*)<\/summary>/#) { return Block(.toggle(open: m.1 != nil), inline(m.2)) }
        if let m = body.wholeMatch(of: #/<aside>(\S+) (.*)<\/aside>/#) { return Block(.callout(String(m.1)), inline(m.2)) }
        if let m = body.wholeMatch(of: #/!\[[^\]]*\]\(([^)]+)\)/#) { return Block(.image(String(m.1))) }
        if let m = body.wholeMatch(of: #/\[((?:\\.|[^\]\\])*)\]\(((?![a-zA-Z]+:)[^)]+\.(pdf|md))\)/#) {
            return Block(m.3 == "pdf" ? .pdf(String(m.2)) : .page(String(m.2)), inline(m.1))
        }
        if let m = body.firstMatch(of: #/^(#{1,3}) /#) { return Block(.heading(m.1.count), inline(body.dropFirst(m.0.count))) }
        if let m = body.firstMatch(of: #/^- \[([ xX])\] /#) { return Block(.todo(m.1 != " "), inline(body.dropFirst(m.0.count))) }
        if body.hasPrefix("- ") || body.hasPrefix("* ") { return Block(.bullet, inline(body.dropFirst(2))) }
        if let m = body.firstMatch(of: #/^\d+\. /#) { return Block(.numbered, inline(body.dropFirst(m.0.count))) }
        if body.hasPrefix(">") { return Block(.quote, inline(body.dropFirst(body.hasPrefix("> ") ? 2 : 1))) }
        if body == "---" { return Block(.divider) }
        if body == "<br>" { return Block(.paragraph) }
        return Block(.paragraph, inline(body))
    }

    private static func cellsOf(_ row: String) -> [String] {
        var cells: [String] = [], current = "", escaped = false
        for ch in row.trimmingCharacters(in: .whitespaces).dropFirst() {
            if escaped { current.append(ch); escaped = false; continue }
            if ch == "\\" { current.append(ch); escaped = true; continue }
            if ch == "|" { cells.append(current.trimmingCharacters(in: .whitespaces)); current = "" } else { current.append(ch) }
        }
        return cells
    }
}
