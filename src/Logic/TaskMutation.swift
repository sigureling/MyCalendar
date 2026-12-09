import Foundation

extension CalendarData {
    func task(_ reference: TaskReference) -> TaskItem? {
        tasks(for: reference.target).first { $0.id == reference.id }
    }

    @discardableResult
    mutating func removeTask(_ reference: TaskReference) -> Bool {
        var tasks = tasks(for: reference.target)
        guard let i = tasks.firstIndex(where: { $0.id == reference.id }) else { return false }
        tasks.remove(at: i)
        setTasks(tasks, for: reference.target)
        if reference.target == .daily {
            let key = reference.id.uuidString
            for day in Array(dailyHistory.keys) {
                dailyHistory[day]?.removeAll { $0 == key }
                if dailyHistory[day]?.isEmpty == true { dailyHistory.removeValue(forKey: day) }
            }
        }
        return true
    }

    mutating func append(_ task: TaskItem, to target: EditTarget, today: String) {
        var task = task
        switch target {
        case .daily: task.created = task.created ?? today
        default: task.created = nil
        }
        var tasks = tasks(for: target)
        tasks.append(task)
        if target.isDay {
            tasks = DaySchedule.lines(tasks, timed: true).map(\.task)
        }
        setTasks(tasks, for: target)
    }

    @discardableResult
    mutating func reschedule(_ id: UUID, on dayKey: String, start: Int, end: Int) -> Bool {
        var list = tasks(on: dayKey)
        guard let i = list.firstIndex(where: { $0.id == id }) else { return false }
        let updated = TimePrefix.retimed(list[i].text, start: start, end: end)
        guard list[i].text != updated else { return false }
        list[i].text = updated
        setTasks(DaySchedule.lines(list, timed: true).map(\.task), on: dayKey)
        return true
    }

    @discardableResult
    mutating func toggle(_ id: UUID, at target: EditTarget, today: String) -> Bool {
        if target == .daily {
            guard daily.contains(where: { $0.id == id }) else { return false }
            setDone(id, on: today, !isDone(id, on: today))
            return true
        }
        var list = tasks(for: target)
        guard let i = list.firstIndex(where: { $0.id == id }) else { return false }
        list[i].done.toggle()
        setTasks(list, for: target)
        return true
    }

    @discardableResult
    mutating func setNote(_ text: String, on dayKey: String) -> Bool {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (notes[dayKey] ?? "") != cleaned else { return false }
        notes[dayKey] = cleaned.isEmpty ? nil : cleaned
        return true
    }

    @discardableResult
    mutating func toggleHabit(_ id: UUID, on dayKey: String, today: String) -> Bool {
        guard dayKey < today, daily.contains(where: { $0.id == id }) else { return false }
        setDone(id, on: dayKey, !isDone(id, on: dayKey))
        return true
    }
}
