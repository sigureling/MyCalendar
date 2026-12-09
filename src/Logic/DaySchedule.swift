import Foundation

enum DaySchedule {
    struct Line: Identifiable, Equatable, Sendable {
        let index: Int
        let task: TaskItem
        let text: String
        var id: UUID { task.id }
    }

    static func lines(_ tasks: [TaskItem], timed: Bool) -> [Line] {
        guard timed else {
            return tasks.indices
                .sorted { (!tasks[$0].done && tasks[$1].done) || (tasks[$0].done == tasks[$1].done && $0 < $1) }
                .map { Line(index: $0, task: tasks[$0], text: tasks[$0].title) }
        }
        let spans = tasks.map { TimePrefix.parse($0.text) }
        return tasks.indices
            .sorted { (spans[$0]?.start ?? Int.max, $0) < (spans[$1]?.start ?? Int.max, $1) }
            .map { i in
                let text = spans[i].map { TimePrefix.clockText($0.start) + ($0.body.isEmpty ? "" : " " + $0.body) }
                return Line(index: i, task: tasks[i], text: text ?? tasks[i].title)
            }
    }
}
