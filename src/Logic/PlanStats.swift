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
        let done = history.mapValues(Set.init)
        let todayKey = Dates.key(today)
        let past = (1 - window ... -1).compactMap { Dates.calendar.date(byAdding: .day, value: $0, to: today) }.map(Dates.key)
        let yesterday = past.last ?? yesterdayKey(today)
        var streakKeys: [String] = []
        var cursor = today
        while let prev = Dates.calendar.date(byAdding: .day, value: -1, to: cursor) {
            let key = Dates.key(prev)
            guard done[key] != nil else { break }
            streakKeys.append(key)
            cursor = prev
        }
        return daily.map { task in
            let id = task.id.uuidString
            let doneToday = done[todayKey]?.contains(id) == true
            let editable = (task.created.map { $0 <= yesterday } ?? true) || done[yesterday]?.contains(id) == true
            var count = doneToday ? 1 : 0
            for key in streakKeys {
                guard done[key]?.contains(id) == true else { break }
                count += 1
            }
            return Row(task: task, past: past.map { done[$0]?.contains(id) == true }, done: doneToday,
                       yesterdayEditable: editable, streak: count)
        }
    }
}
