import Foundation

enum CaptureMonth {
    static func date(exif text: String, calendar: Calendar = .current) -> Date? {
        let n = text.split(whereSeparator: { ": ".contains($0) }).prefix(6).compactMap { Int($0) }
        guard n.count == 6, n[0] >= 1900, (1...12).contains(n[1]), (1...31).contains(n[2]) else { return nil }
        return calendar.date(from: DateComponents(year: n[0], month: n[1], day: n[2], hour: n[3], minute: n[4], second: n[5]))
    }
}
