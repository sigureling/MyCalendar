import Foundation

enum Dates {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.timeZone = .current
        return c
    }()

    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return key(year: c.year ?? 0, month: c.month ?? 0, day: c.day ?? 0)
    }

    struct DayParts: Equatable, Sendable {
        let key: String
        let year: Int
        let month: Int
        let day: Int
        let weekdayIndex: Int
    }

    static func parts(_ date: Date) -> DayParts {
        let c = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        let (y, m, d) = (c.year ?? 0, c.month ?? 0, c.day ?? 0)
        return DayParts(key: key(year: y, month: m, day: d), year: y, month: m, day: d, weekdayIndex: ((c.weekday ?? 1) + 5) % 7)
    }

    static func gridParts(from p: DayParts) -> [DayParts] {
        let firstWeekday = ((p.weekdayIndex - (p.day - 1)) % 7 + 7) % 7
        let count = firstWeekday + daysInMonth(month: p.month, year: p.year) > 35 ? 42 : 35
        guard let first = calendar.date(from: DateComponents(year: p.year, month: p.month, day: 1)),
              let start = calendar.date(byAdding: .day, value: -firstWeekday, to: first) else { return [] }
        return (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }.map(parts)
    }

    static func key(year: Int, month: Int, day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    static let twoDigits: [String] = (0...99).map { $0 < 10 ? "0\($0)" : "\($0)" }

    static func daysInMonth(month: Int, year: Int) -> Int {
        switch month {
        case 1, 3, 5, 7, 8, 10, 12: 31
        case 4, 6, 9, 11: 30
        case 2: isLeapYear(year) ? 29 : 28
        default: 0
        }
    }

    private static func isLeapYear(_ year: Int) -> Bool {
        (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
    }

    static func now() -> Date { Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down)) }

    static func startOfDay(_ date: Date) -> Date { calendar.startOfDay(for: date) }

    static func date(fromKey key: String) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    static func weekdayIndex(_ date: Date) -> Int {
        let w = calendar.component(.weekday, from: date)
        return (w + 5) % 7
    }

    static func monday(of date: Date) -> Date {
        calendar.date(byAdding: .day, value: -weekdayIndex(date), to: startOfDay(date)) ?? date
    }

    static let weekdayNames = ["一", "二", "三", "四", "五", "六", "日"]

    static func dayHeading(_ key: String) -> (date: String, weekday: String) {
        guard let date = date(fromKey: key) else { return (key, "") }
        let p = parts(date)
        return ("\(p.month)月\(p.day)日", "周\(weekdayNames[p.weekdayIndex])")
    }

    static func monthTitle(_ month: Date) -> String {
        let c = calendar.dateComponents([.year, .month], from: month)
        return "\(c.year ?? 0)年\(c.month ?? 0)月"
    }

    static func year(_ date: Date) -> Int { calendar.component(.year, from: date) }
    static func month(_ date: Date) -> Int { calendar.component(.month, from: date) }

    static func minute(_ date: Date) -> Int {
        let p = calendar.dateComponents([.hour, .minute], from: date)
        return (p.hour ?? 0) * 60 + (p.minute ?? 0)
    }

    static func weekDistance(from start: Date, to date: Date) -> Int {
        let days = calendar.dateComponents([.day], from: monday(of: start), to: monday(of: date)).day ?? 0
        return days / 7
    }

    static func nextMidnight(after date: Date) -> Date {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfDay(date)) ?? date
        return calendar.date(byAdding: .second, value: 1, to: tomorrow) ?? tomorrow
    }
}
