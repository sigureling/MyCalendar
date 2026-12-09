import Foundation

enum Inline {
    static let softBreak = "\u{2028}"

    static func serialize(_ text: InlineText) -> String {
        text.runs.map { run in
            if run.marks.contains(.code) {
                let fence = run.text.contains("`") ? "``" : "`"
                return wrap(fence + run.text + fence, marks: run.marks.subtracting([.code]), link: run.link)
            }
            let body = run.text.map { ch -> String in
                if ch == "\u{2028}" { return "<br>" }
                return "\\*_~`[]<|".contains(ch) ? "\\\(ch)" : String(ch)
            }.joined()
            return wrap(body, marks: run.marks, link: run.link)
        }.joined()
    }

    private static func wrap(_ body: String, marks: Set<Mark>, link: String?) -> String {
        var s = body
        if marks.contains(.italic) { s = "_\(s)_" }
        if marks.contains(.bold) { s = "**\(s)**" }
        if marks.contains(.strike) { s = "~~\(s)~~" }
        if marks.contains(.underline) { s = "<u>\(s)</u>" }
        if let link { s = "[\(s)](\(link))" }
        return s
    }

    static func parse(_ source: String) -> InlineText {
        var runs: [Run] = []
        var marks: Set<Mark> = []
        parse(Array(source), marks: &marks, link: nil, into: &runs)
        return InlineText(runs)
    }

    private static func parse(_ chars: [Character], marks: inout Set<Mark>, link: String?, into runs: inout [Run]) {
        var i = 0
        func emit(_ text: String, _ extra: Set<Mark> = []) { runs.append(Run(text, marks: marks.union(extra), link: link)) }
        func at(_ token: String) -> Bool { chars[i...].starts(with: token) }
        func toggle(_ mark: Mark) { if marks.contains(mark) { marks.remove(mark) } else { marks.insert(mark) } }
        while i < chars.count {
            let c = chars[i]
            if c == "\\", i + 1 < chars.count { emit(String(chars[i + 1])); i += 2; continue }
            if at("<br>") { emit(softBreak); i += 4; continue }
            if at("<u>") { marks.insert(.underline); i += 3; continue }
            if at("</u>") { marks.remove(.underline); i += 4; continue }
            if at("**") { toggle(.bold); i += 2; continue }
            if at("~~") { toggle(.strike); i += 2; continue }
            if c == "_" || c == "*" {
                if marks.contains(.italic) || chars[(i + 1)...].contains(c) {
                    toggle(.italic); i += 1; continue
                }
            }
            if c == "`" {
                let fence = at("``") ? 2 : 1
                let rest = chars[(i + fence)...]
                if let end = String(rest).range(of: String(repeating: "`", count: fence)) {
                    let code = String(String(rest)[..<end.lowerBound])
                    emit(code, [.code])
                    i += fence * 2 + code.count
                    continue
                }
            }
            if c == "[", let close = closing(chars, from: i), close + 1 < chars.count, chars[close + 1] == "(",
               let end = chars[(close + 2)...].firstIndex(of: ")") {
                var inner = marks
                parse(Array(chars[(i + 1)..<close]), marks: &inner, link: String(chars[(close + 2)..<end]), into: &runs)
                i = end + 1
                continue
            }
            emit(String(c))
            i += 1
        }
    }

    private static func closing(_ chars: [Character], from start: Int) -> Int? {
        var depth = 0, i = start
        while i < chars.count {
            switch chars[i] {
            case "\\": i += 1
            case "[": depth += 1
            case "]": depth -= 1; if depth == 0 { return i }
            default: break
            }
            i += 1
        }
        return nil
    }
}
