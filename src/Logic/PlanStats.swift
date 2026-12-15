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

    static func yesterdayKey(_ today: Date) -> String {
        Dates.key(Dates.calendar.date(byAdding: .day, value: -1, to: today) ?? today)
    }

    static func rows(history: [String: [String]], daily: [TaskItem], today: Date) -> [Row] {
        guard !daily.isEmpty else { return [] }
        let todayIDs = Set(history[Dates.key(today)] ?? [])
        let yesterday = yesterdayKey(today)
        var days = [Set<String>]()
        var cursor = today
        var active = Set(daily.map { $0.id.uuidString })
        while days.count < window - 1 || !active.isEmpty {
            guard let previous = Dates.calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            let ids = Set(history[Dates.key(previous)] ?? [])
            active.formIntersection(ids)
            days.append(ids)
            cursor = previous
        }
        return daily.map { task in
            let id = task.id.uuidString
            let done = todayIDs.contains(id)
            let past = days.prefix(window - 1).reversed().map { $0.contains(id) }
            let editable = (task.created.map { $0 <= yesterday } ?? true) || past.last == true
            let streak = days.prefix { $0.contains(id) }.count + (done ? 1 : 0)
            return Row(task: task, past: past, done: done, yesterdayEditable: editable, streak: streak)
        }
    }
}
