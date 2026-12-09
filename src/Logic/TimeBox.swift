import Foundation

struct TimeBox: Equatable, Sendable {
    let id: UUID
    let text: String
    let start: Date
    let end: Date?
    let isDone: Bool

    static let grace: TimeInterval = 10 * 60

    static func today(in data: CalendarData, dayKey: String) -> [TimeBox] {
        guard let day = Dates.date(fromKey: dayKey) else { return [] }
        let parts = Dates.parts(day)
        return data.tasks(on: dayKey).compactMap { parse($0, on: parts) }
    }

    static func parse(_ task: TaskItem, on day: Dates.DayParts) -> TimeBox? {
        guard let span = TimePrefix.parse(task.text), let start = date(day, minute: span.start) else { return nil }
        let end = span.end.flatMap { date(day, minute: $0) }.flatMap { $0 > start ? $0 : nil }
        return TimeBox(id: task.id, text: task.text, start: start, end: end, isDone: task.done)
    }

    static func next(after now: Date, in boxes: [TimeBox]) -> TimeBox? {
        boxes.filter { !$0.isDone && $0.start > now }.min { $0.start < $1.start }
    }

    static func due(at now: Date, in boxes: [TimeBox]) -> TimeBox? {
        boxes.filter {
            guard !$0.isDone, $0.start <= now else { return false }
            return now < max($0.start.addingTimeInterval(grace), $0.end ?? $0.start)
        }.max { $0.start < $1.start }
    }

    private static func date(_ day: Dates.DayParts, minute: Int) -> Date? {
        Dates.calendar.date(from: DateComponents(
            year: day.year, month: day.month, day: day.day, hour: minute / 60, minute: minute % 60, second: 0))
    }
}
