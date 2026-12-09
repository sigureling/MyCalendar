import Foundation

enum Fmt {
    static let locale = Locale(identifier: "zh_CN")

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = format
        return formatter
    }

    private static let longDay = formatter("yyyy年M月d日 EEE")
    private static let shortDayFormatter = formatter("M月d日")
    private static let compactDayFormatter = formatter("M/d EEE")
    private static let tickDayFormatter = formatter("M/d")

    static func dayLabel(_ day: Int, in trip: Trip) -> String {
        trip.date(ofDay: day).map(shortDay) ?? "第 \(day + 1) 天"
    }

    static func compactDay(_ day: Int, in trip: Trip) -> String {
        trip.date(ofDay: day).map { compactDayFormatter.string(from: $0) } ?? "D\(day + 1)"
    }

    static func day(_ date: Date) -> String { longDay.string(from: date) }
    static func shortDay(_ date: Date) -> String { shortDayFormatter.string(from: date) }
    static func tickDay(_ date: Date) -> String { tickDayFormatter.string(from: date) }

    static func tripRange(start: Date?, end: Date?) -> String {
        range(start: start, end: end) { day($0) } ?? "日期未定"
    }

    static func shortTripRange(start: Date?, end: Date?) -> String? {
        range(start: start, end: end) { shortDay($0) }
    }

    private static func range(start: Date?, end: Date?, format: (Date) -> String) -> String? {
        switch (start, end) {
        case let (s?, e?): "\(format(s))–\(format(e))"
        case let (s?, nil): "\(format(s)) 出发"
        case let (nil, e?): "\(format(e)) 结束"
        case (nil, nil): nil
        }
    }

    static func stayDates(_ time: StopTime, in trip: Trip) -> String {
        if let start = trip.date(ofDay: time.startDay), let end = trip.date(ofDay: time.endDay) {
            return time.nights == 0 ? shortDay(start) : "\(shortDay(start))–\(shortDay(end))"
        }
        let start = time.startDay + 1, end = time.endDay + 1
        return time.nights == 0 ? "第 \(start) 天" : "第 \(start)–\(end) 天"
    }

    static func stay(_ time: StopTime, in trip: Trip) -> String {
        "\(stayDates(time, in: trip)) · \(time.nights == 0 ? "当天" : "\(time.nights) 晚")"
    }
}
