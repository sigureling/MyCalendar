import Foundation

enum ShotDays {
    static func group<T>(_ items: [T], date: (T) -> Date, name: (T) -> String, calendar: Calendar) -> [(day: Date, items: [T])] {
        let sorted = items.sorted { a, b in
            let (x, y) = (date(a), date(b))
            return x == y ? name(a).localizedStandardCompare(name(b)) == .orderedAscending : x > y
        }
        var days: [(day: Date, items: [T])] = []
        for item in sorted {
            let day = calendar.startOfDay(for: date(item))
            if days.last?.day == day { days[days.count - 1].items.append(item) } else { days.append((day: day, items: [item])) }
        }
        return days
    }
}
