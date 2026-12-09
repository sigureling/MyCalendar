import Foundation

public enum Shortcuts {
    public static func block(_ typed: String) -> Kind? {
        switch typed {
        case "# ": .heading(1)
        case "## ": .heading(2)
        case "### ": .heading(3)
        case "- ", "* ", "+ ": .bullet
        case "[] ", "[ ] ": .todo(false)
        case "[x] ": .todo(true)
        case "> ": .toggle(open: true)
        case "\" ", "“ ", "” ": .quote
        case "```": .code("")
        case "---": .divider
        default: typed.wholeMatch(of: #/\d+\. /#) != nil ? .numbered : nil
        }
    }

    public struct InlineHit: Equatable {
        public let whole: NSRange
        public let inner: NSRange
        public let mark: Mark
    }

    public static func inline(_ text: String, caret: Int) -> InlineHit? {
        let ns = text as NSString
        let head = ns.substring(to: caret)
        for (open, mark) in [("**", Mark.bold), ("~~", .strike), ("`", .code), ("*", .italic), ("_", .italic)] where head.hasSuffix(open) {
            let body = String(head.dropLast(open.count))
            guard let start = body.range(of: open, options: .backwards) else { continue }
            let inner = String(body[start.upperBound...])
            guard !inner.isEmpty, inner.first != " ", inner.last != " ", !inner.contains(open.first!) else { continue }
            if open == "*", body[..<start.lowerBound].hasSuffix("*") { continue }
            if open == "_", let before = body[..<start.lowerBound].last, !before.isWhitespace { continue }
            let location = (String(body[..<start.lowerBound]) as NSString).length
            let innerLength = (inner as NSString).length, openLength = (open as NSString).length
            return InlineHit(whole: NSRange(location: location, length: innerLength + openLength * 2),
                             inner: NSRange(location: location + openLength, length: innerLength), mark: mark)
        }
        return nil
    }
}
