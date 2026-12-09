import Foundation

enum EditTarget: Hashable, Sendable {
    case day(String)
    case daily
    case backlog

    var isDay: Bool {
        if case .day = self { true } else { false }
    }

    var dayKey: String? {
        if case .day(let key) = self { key } else { nil }
    }

    var usesItemEditing: Bool { self != .backlog }
}

enum EditField: Hashable, Sendable {
    case list
    case title(UUID)

    var taskID: UUID? {
        if case .title(let id) = self { id } else { nil }
    }
}

struct TaskReference: Hashable, Sendable {
    let target: EditTarget
    let id: UUID
}
