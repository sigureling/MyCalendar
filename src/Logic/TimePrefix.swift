import Foundation

enum TimePrefix {
    struct Span: Equatable, Sendable {
        let start: Int
        let end: Int?
        let body: String

        var title: String { body.isEmpty ? "未命名" : body }
        var timeText: String { end.map { TimePrefix.rangeText(start, $0) } ?? TimePrefix.clockText(start) }
    }

    private enum Meridiem {
        case am, pm, noon
    }

    private static let meridiems: [(String, Meridiem)] = [
        ("上午", .am), ("早上", .am), ("中午", .noon), ("下午", .pm), ("晚上", .pm),
    ]
    private static let pointMinutes: [(String, Int)] = [("半", 30), ("一刻", 15), ("三刻", 45)]

    private struct Token {
        let hour: Int
        let minute: Int
        let meridiem: Meridiem?
        let hasUnit: Bool
        let hasDian: Bool
        let end: String.Index
    }

    static func parse(_ text: String) -> Span? {
        guard couldStartWithTime(text) else { return nil }
        return parseRange(text) ?? parseSingle(text)
    }

    static func clockText(_ minute: Int) -> String {
        Dates.twoDigits[minute / 60] + ":" + Dates.twoDigits[minute % 60]
    }

    static func rangeText(_ start: Int, _ end: Int, _ dash: String = "-") -> String { clockText(start) + dash + clockText(end) }

    static func retimed(_ text: String, start: Int, end: Int) -> String {
        let body = parse(text)?.body ?? text.trimmingCharacters(in: .whitespaces)
        let prefix = rangeText(start, end)
        return body.isEmpty ? prefix : prefix + " " + body
    }

    private static func couldStartWithTime(_ text: String) -> Bool {
        text.first { !$0.isWhitespace }.map { $0.isNumber || "上午下午早上晚上中午".contains($0) } ?? false
    }

    private static func parseRange(_ text: String) -> Span? {
        guard let t1 = scanToken(in: text, from: text.startIndex, allowBareHour: true) else { return nil }
        var i = skipSpaces(in: text, from: t1.end)
        guard i < text.endIndex, "-~–—至到".contains(text[i]) else { return nil }
        i = skipSpaces(in: text, from: text.index(after: i))
        guard let t2 = scanToken(in: text, from: i, allowBareHour: true),
              validBoundary(in: text, after: t2, pairedWith: t1) else { return nil }

        var firstMeridiem = t1.meridiem
        if firstMeridiem == nil, !t1.hasUnit, let m2 = t2.meridiem, m2 == .pm,
           (1...11).contains(t1.hour), (1...12).contains(t2.hour), (t1.hour % 12) < (t2.hour % 12) {
            firstMeridiem = .pm
        }
        guard let start = resolve(hour: t1.hour, minute: t1.minute, meridiem: firstMeridiem) else { return nil }
        var end = resolve(hour: t2.hour, minute: t2.minute, meridiem: t2.meridiem, allowMidnight: true)
        if (end == nil || end! <= start), t2.meridiem == nil, start >= 720,
           let pmEnd = resolve(hour: t2.hour, minute: t2.minute, meridiem: nil, fallbackPM: true),
           pmEnd > start {
            end = pmEnd
        }
        guard let validEnd = end else { return nil }
        if !t1.hasUnit && !t2.hasUnit && validEnd <= start { return nil }
        return Span(start: start, end: validEnd > start ? validEnd : nil, body: body(text, after: t2.end))
    }

    private static func parseSingle(_ text: String) -> Span? {
        guard let t = scanToken(in: text, from: text.startIndex, allowBareHour: false),
              t.hasUnit,
              validSingleBoundary(in: text, after: t),
              let start = resolve(hour: t.hour, minute: t.minute, meridiem: t.meridiem) else { return nil }
        return Span(start: start, end: nil, body: body(text, after: t.end))
    }

    private static func validBoundary(in text: String, after t2: Token, pairedWith t1: Token) -> Bool {
        if !t1.hasUnit && !t2.hasUnit {
            return t2.end == text.endIndex || text[t2.end].isWhitespace
        }
        return validSingleBoundary(in: text, after: t2)
    }

    private static func validSingleBoundary(in text: String, after token: Token) -> Bool {
        guard token.end < text.endIndex else { return true }
        let ch = text[token.end]
        if ch.isWhitespace { return true }
        if token.hasDian { return !ch.isASCII || (!ch.isNumber && !ch.isLetter) }
        return !ch.isASCII && !ch.isPunctuation
    }

    private static func scanToken(in text: String, from start: String.Index, allowBareHour: Bool) -> Token? {
        var i = skipSpaces(in: text, from: start)
        let meridiem = scanChineseMeridiem(in: text, at: &i)
        i = skipSpaces(in: text, from: i)
        guard let (hour, afterHour) = scanDigits(in: text, from: i, maxCount: 2) else { return nil }
        i = afterHour

        if i < text.endIndex, ":：.".contains(text[i]) {
            let sep = text[i]
            let afterSep = text.index(after: i)
            if let (minute, afterMin) = scanDigits(in: text, from: afterSep, maxCount: 2),
               text.distance(from: afterSep, to: afterMin) == 2, (0...59).contains(minute) {
                if sep == ".", afterMin < text.endIndex, text[afterMin] == "." { return nil }
                var cur = afterMin
                if cur < text.endIndex, text[cur] == "分" { cur = text.index(after: cur) }
                let eng = scanEnglishMeridiem(in: text, from: cur)
                return Token(hour: hour, minute: minute, meridiem: eng?.0 ?? meridiem,
                             hasUnit: true, hasDian: false, end: eng?.1 ?? cur)
            }
            if !allowBareHour { return nil }
        }

        if i < text.endIndex, text[i] == "点" {
            var cur = text.index(after: i)
            var minute = 0
            if let (word, m) = Self.pointMinutes.first(where: { text[cur...].hasPrefix($0.0) }) {
                minute = m
                cur = text.index(cur, offsetBy: word.count)
            } else if let (m, afterM) = scanDigits(in: text, from: cur, maxCount: 2), (0...59).contains(m) {
                minute = m
                cur = afterM
                if cur < text.endIndex, text[cur] == "分" { cur = text.index(after: cur) }
            }
            return Token(hour: hour, minute: minute, meridiem: meridiem, hasUnit: true, hasDian: true, end: cur)
        }

        if let (eng, afterEng) = scanEnglishMeridiem(in: text, from: i) {
            return Token(hour: hour, minute: 0, meridiem: eng, hasUnit: true, hasDian: false, end: afterEng)
        }

        guard allowBareHour else { return nil }
        return Token(hour: hour, minute: 0, meridiem: meridiem, hasUnit: meridiem != nil, hasDian: false, end: i)
    }

    private static func scanChineseMeridiem(in text: String, at i: inout String.Index) -> Meridiem? {
        let slice = text[i...]
        for (prefix, value) in Self.meridiems {
            if slice.hasPrefix(prefix) {
                i = text.index(i, offsetBy: prefix.count)
                return value
            }
        }
        return nil
    }

    private static func scanEnglishMeridiem(in text: String, from index: String.Index) -> (Meridiem, String.Index)? {
        let i = skipSpaces(in: text, from: index)
        guard i < text.endIndex else { return nil }
        let lower = text[i].lowercased()
        guard lower == "a" || lower == "p" else { return nil }
        let next = text.index(after: i)
        guard next < text.endIndex, text[next].lowercased() == "m" else { return nil }
        let after = text.index(after: next)
        if after < text.endIndex, text[after].isASCII && text[after].isLetter { return nil }
        return (lower == "p" ? .pm : .am, after)
    }

    private static func scanDigits(in text: String, from start: String.Index, maxCount: Int) -> (Int, String.Index)? {
        var i = start
        var count = 0
        var value = 0
        while i < text.endIndex, let d = text[i].wholeNumberValue, text[i].isASCII {
            if count == maxCount { return nil }
            value = value * 10 + d
            count += 1
            i = text.index(after: i)
        }
        return count > 0 ? (value, i) : nil
    }

    private static func skipSpaces(in text: String, from index: String.Index) -> String.Index {
        var i = index
        while i < text.endIndex, text[i].isWhitespace, !text[i].isNewline { i = text.index(after: i) }
        return i
    }

    private static func resolve(hour h: Int, minute m: Int, meridiem: Meridiem?,
                                fallbackPM: Bool = false, allowMidnight: Bool = false) -> Int? {
        guard (0...59).contains(m) else { return nil }
        switch meridiem {
        case .some(let meridiem):
            guard (1...12).contains(h) else { return nil }
            return switch meridiem {
            case .am: (h % 12) * 60 + m
            case .pm: ((h % 12) + 12) * 60 + m
            case .noon: (h < 11 ? h + 12 : h) * 60 + m
            }
        case nil:
            if fallbackPM {
                guard (1...11).contains(h) else { return nil }
                return (h + 12) * 60 + m
            }
            if allowMidnight, h == 24, m == 0 { return 1440 }
            guard (0...23).contains(h) else { return nil }
            return h * 60 + m
        }
    }

    private static func body(_ text: String, after index: String.Index) -> String {
        String(text[index...]).trimmingCharacters(in: .whitespaces)
    }
}
