import Foundation

struct EditSession: Equatable, Sendable {
    let target: EditTarget
    let field: EditField
    let snapshot: CalendarData
    var text: String
    let caretLine: Int?
    var preservedPrefix: String?

    init(target: EditTarget, data: CalendarData, caretLine: Int?, field: EditField = .list) {
        self.target = target
        self.field = field
        snapshot = data
        let tasks = data.tasks(for: target)
        switch field {
        case .list:
            text = Reconcile.text(from: tasks)
            preservedPrefix = nil
        case .title(let id):
            let raw = tasks.first { $0.id == id }?.text ?? ""
            if target.isDay, let span = TimePrefix.parse(raw) {
                text = span.body
                preservedPrefix = span.timeText
            } else {
                text = raw
                preservedPrefix = nil
            }
        case .requirement(let id):
            text = tasks.first { $0.id == id }?.requirement ?? ""
            preservedPrefix = nil
        }
        self.caretLine = caretLine
    }

    static func accepts(_ target: EditTarget, field: EditField, in data: CalendarData) -> Bool {
        switch field {
        case .list: !target.usesItemEditing
        case .title(let id): target.usesItemEditing && data.task(TaskReference(target: target, id: id)) != nil
        case .requirement(let id): target == .daily && data.task(TaskReference(target: target, id: id)) != nil
        }
    }

    static func flatten(_ text: String) -> String {
        text.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }

    private static func multiline(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func tasks(from text: String) -> [TaskItem] {
        var tasks = snapshot.tasks(for: target)
        switch field {
        case .list:
            return Reconcile.tasks(fromText: text, matching: tasks)
        case .title(let id):
            guard let i = tasks.firstIndex(where: { $0.id == id }) else { return tasks }
            let cleaned = target.isDay ? Self.multiline(text) : Self.flatten(text)
            if target.isDay, let prefix = preservedPrefix {
                tasks[i].text = TimePrefix.parse(cleaned) != nil ? cleaned
                    : (cleaned.isEmpty ? prefix : prefix + " " + cleaned)
                return DaySchedule.lines(tasks, timed: true).map(\.task)
            }
            tasks[i].text = cleaned
            return tasks
        case .requirement(let id):
            guard let i = tasks.firstIndex(where: { $0.id == id }) else { return tasks }
            let cleaned = Self.flatten(text)
            tasks[i].requirement = cleaned.isEmpty ? nil : cleaned
            return tasks
        }
    }
}
