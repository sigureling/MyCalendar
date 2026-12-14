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
        boxes.reduce(nil) { (best: TimeBox?, box: TimeBox) -> TimeBox? in
            guard !box.isDone, box.start > now, best.map({ box.start < $0.start }) ?? true else { return best }
            return box
        }
    }

    static func due(at now: Date, in boxes: [TimeBox]) -> TimeBox? {
        boxes.reduce(nil) { (best: TimeBox?, box: TimeBox) -> TimeBox? in
            guard !box.isDone, box.start <= now,
                  now < max(box.start.addingTimeInterval(grace), box.end ?? box.start),
                  best.map({ box.start > $0.start }) ?? true else { return best }
            return box
        }
    }

    private static func date(_ day: Dates.DayParts, minute: Int) -> Date? {
        Dates.calendar.date(from: DateComponents(
            year: day.year, month: day.month, day: day.day, hour: minute / 60, minute: minute % 60, second: 0))
    }
}
