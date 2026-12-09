import Foundation

enum Reconcile {
    static func tasks(fromText text: String, matching old: [TaskItem]) -> [TaskItem] {
        let lines = text
            .split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var pool = Dictionary(grouping: old.indices) { old[$0].text }
        return lines.map { line in
            guard let index = pool[line]?.first else { return TaskItem(text: line) }
            pool[line]?.removeFirst()
            return old[index]
        }
    }

    static func text(from tasks: [TaskItem]) -> String { tasks.map(\.text).joined(separator: "\n") }
}
