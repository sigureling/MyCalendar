import Foundation

enum PlanStats {
    struct Row: Equatable, Sendable {
        let task: TaskItem
        let past: [Bool]
        let done: Bool
        let yesterdayEditable: Bool
        let streak: Int

        var id: UUID { task.id }
        var text: String { task.title }
    }

    static let window = 7

    static func recentDays(_ today: Date) -> [Date] {
        (1 - window ... 0).compactMap { Dates.calendar.date(byAdding: .day, value: $0, to: today) }
    }

    static func yesterdayKey(_ today: Date) -> String {
        Dates.key(Dates.calendar.date(byAdding: .day, value: -1, to: today) ?? today)
    }

    static func leftCount(_ count: Int, perColumn: Int) -> Int {
        min(count, max(perColumn, (count + 1) / 2))
    }

    static func rows(history: [String: [String]], daily: [TaskItem], today: Date) -> [Row] {
        guard !daily.isEmpty else { return [] }
        let past = recentDays(today).dropLast().map(Dates.key)
        let todayKey = Dates.key(today)
        let yesterday = yesterdayKey(today)
        return daily.map { task in
            let id = task.id.uuidString
            func mark(_ key: String) -> Bool { history[key]?.contains(id) == true }
            let doneToday = mark(todayKey)
            let editable = (task.created.map { $0 <= yesterday } ?? true) || mark(yesterday)
            var count = doneToday ? 1 : 0
            var cursor = today
            while let prev = Dates.calendar.date(byAdding: .day, value: -1, to: cursor),
                  mark(Dates.key(prev)) {
                count += 1
                cursor = prev
            }
            return Row(task: task, past: past.map(mark), done: doneToday,
                       yesterdayEditable: editable, streak: count)
        }
    }
}
