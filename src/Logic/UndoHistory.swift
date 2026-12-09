struct UndoHistory {
    private static let depth = 100

    private var undoStack: [CalendarData] = []
    private var redoStack: [CalendarData] = []

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    mutating func record(_ snapshot: CalendarData) {
        redoStack.removeAll()
        append(snapshot)
    }

    mutating func undo(current: CalendarData) -> CalendarData? {
        guard let previous = undoStack.popLast() else { return nil }
        redoStack.append(current)
        return previous
    }

    mutating func redo(current: CalendarData) -> CalendarData? {
        guard let next = redoStack.popLast() else { return nil }
        append(current)
        return next
    }

    mutating func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
    }

    private mutating func append(_ snapshot: CalendarData) {
        undoStack.append(snapshot)
        if undoStack.count > Self.depth { undoStack.removeFirst() }
    }
}
