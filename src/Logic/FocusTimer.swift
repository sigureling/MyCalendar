import Foundation

enum FocusTimer {
    static let defaultMinutes = 25

    struct ActiveTask: Equatable, Sendable {
        let id: UUID
        let dayKey: String
        let title: String
        let start: Int
        let end: Int

        var timeRange: String { TimePrefix.rangeText(start, end, "–") }
    }

    static func activeTask(from block: RailPlan.Block, dayKey: String) -> ActiveTask {
        ActiveTask(id: block.task.id, dayKey: dayKey, title: block.span.title, start: block.span.start, end: block.resolvedEnd)
    }

    static func remainingMinutes(for task: ActiveTask, now: Date = Dates.now()) -> Int {
        let full = max(1, min(180, task.end - task.start))
        guard task.dayKey == Dates.key(now) else { return full }
        return max(1, min(full, task.end - Dates.minute(now)))
    }

    static func activeTask(from task: TaskItem, dayKey: String, defaultStart: Int) -> ActiveTask {
        let span = TimePrefix.parse(task.text)
        let start = span?.start ?? defaultStart
        return ActiveTask(id: task.id, dayKey: dayKey, title: span?.title ?? task.title, start: start,
                          end: span?.end ?? min(1440, start + RailPlan.openEndMinutes))
    }

    static func format(seconds: Int) -> String {
        let clamped = max(0, seconds)
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }
}
