import Foundation

struct DayModel: Equatable, Sendable {
    let key: String
    let day: Int
    let inMonth: Bool
    let isToday: Bool
    let isRest: Bool
    let isHoliday: Bool
    let subtext: String?
    let agenda: [DaySchedule.Line]
    let note: String
}

struct HolidayMark: Equatable, Sendable {
    var title: String
    var isWorkday: Bool
}

struct MonthGrid: Sendable {
    let days: [DayModel]
    let weekOffsets: [Int]

    var rows: Int { days.count / 7 }
}

enum MonthModel {
    static func grid(displayMonth: Date, todayKey: String, data: CalendarData, holidays: [String: HolidayMark]) -> MonthGrid {
        let monthParts = Dates.parts(displayMonth)
        let grid = Dates.gridParts(from: monthParts)
        let birthdays = Birthdays.marks(data.birthdays)
        var weekOffsets: [Int] = []
        if let reference = data.settings.referenceDate.flatMap(Dates.date(fromKey:)),
           let firstKey = grid.first?.key, let firstDate = Dates.date(fromKey: firstKey) {
            let first = Dates.weekDistance(from: reference, to: firstDate)
            weekOffsets = (0..<(grid.count / 7)).map { first + $0 }
        }
        let days = grid.map { p in
            let mark = holidays[p.key]
            let birthday = birthdays[p.month * 32 + p.day]
            let tasks = data.tasks(on: p.key)
            return DayModel(key: p.key, day: p.day, inMonth: p.year == monthParts.year && p.month == monthParts.month,
                isToday: p.key == todayKey,
                isRest: mark.map { !$0.isWorkday } ?? (p.weekdayIndex >= 5),
                isHoliday: mark != nil,
                subtext: mark?.title
                    ?? birthday
                    ?? Festivals.gregorian(month: p.month, day: p.day, weekdayIndex: p.weekdayIndex),
                agenda: DaySchedule.lines(tasks, timed: true),
                note: data.notes[p.key] ?? ""
            )
        }
        return MonthGrid(days: days, weekOffsets: weekOffsets)
    }
}
