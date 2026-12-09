import Foundation

enum AlbumText {
    static func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        let (h, m, s) = (total / 3600, total / 60 % 60, total % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    static func span(_ dates: [Date], calendar: Calendar = .current) -> String? {
        guard let first = dates.min(), let last = dates.max() else { return nil }
        func month(_ date: Date) -> String {
            let c = calendar.dateComponents([.year, .month], from: date)
            return "\(c.year ?? 0) 年 \(c.month ?? 0) 月"
        }
        let (a, b) = (month(first), month(last))
        return a == b ? a : "\(a) – \(b)"
    }

    static func day(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0).\(c.month ?? 0).\(c.day ?? 0)"
    }
}
