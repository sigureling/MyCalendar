import Foundation

enum DaySchedule {
    struct Line: Identifiable, Equatable, Sendable {
        let index: Int
        let task: TaskItem
        let text: String
        var id: UUID { task.id }
    }

    static func lines(_ tasks: [TaskItem], timed: Bool) -> [Line] {
        guard !tasks.isEmpty else { return [] }
        guard timed else {
            return tasks.indices
                .sorted { (tasks[$0].done ? 1 : 0, $0) < (tasks[$1].done ? 1 : 0, $1) }
                .map { Line(index: $0, task: tasks[$0], text: tasks[$0].title) }
        }
        let spans = tasks.map { TimePrefix.parse($0.text) }
        return tasks.indices
            .sorted { (spans[$0]?.start ?? Int.max, $0) < (spans[$1]?.start ?? Int.max, $1) }
            .map { i in
                guard let span = spans[i] else { return Line(index: i, task: tasks[i], text: tasks[i].title) }
                return Line(index: i, task: tasks[i], text: TimePrefix.clockText(span.start) + (span.body.isEmpty ? "" : " " + span.body))
            }
    }
}
