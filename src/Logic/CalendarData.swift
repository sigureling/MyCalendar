import Foundation

struct WindowSize: Codable, Equatable, Sendable {
    var width: Double
    var height: Double

    init(width: Double, height: Double) {
        self.width = width.rounded()
        self.height = height.rounded()
    }
}

struct Birthday: Codable, Hashable, Sendable {
    var name: String
    var month: Int
    var day: Int
}

struct AppSettings: Codable, Equatable, Sendable {
    var referenceDate: String?
    var windowSize: WindowSize?
    var style: VisualStyle?
}

struct CalendarData: Codable, Equatable, Sendable {
    var settings = AppSettings()
    var daily: [TaskItem] = []
    var backlog: [TaskItem] = []
    var dailyHistory: [String: [String]] = [:]
    var days: [String: [TaskItem]] = [:]
    var birthdays: [Birthday] = []
    var notes: [String: String] = [:]

    func tasks(on key: String) -> [TaskItem] { days[key] ?? [] }

    mutating func setTasks(_ tasks: [TaskItem], on key: String) { days[key] = tasks.isEmpty ? nil : tasks }

    var taskCount: Int { days.values.reduce(0) { $0 + $1.count } }

    func isDone(_ id: UUID, on dayKey: String) -> Bool {
        dailyHistory[dayKey]?.contains(id.uuidString) == true
    }

    mutating func setDone(_ id: UUID, on dayKey: String, _ done: Bool) {
        var ids = dailyHistory[dayKey] ?? []
        let key = id.uuidString
        if done {
            guard !ids.contains(key) else { return }
            ids.append(key)
        } else {
            guard let i = ids.firstIndex(of: key) else { return }
            ids.remove(at: i)
        }
        dailyHistory[dayKey] = ids.isEmpty ? nil : ids
    }

    func tasks(for target: EditTarget) -> [TaskItem] {
        switch target {
        case .day(let k): tasks(on: k)
        case .daily: daily
        case .backlog: backlog
        }
    }

    mutating func setTasks(_ tasks: [TaskItem], for target: EditTarget) {
        switch target {
        case .day(let k): setTasks(tasks, on: k)
        case .daily: daily = tasks
        case .backlog: backlog = tasks
        }
    }
}

extension CalendarData {
    enum CodingKeys: String, CodingKey {
        case settings, days, daily, backlog, dailyHistory, birthdays, notes
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(settings, forKey: .settings)
        try c.encode(days, forKey: .days)
        if !daily.isEmpty { try c.encode(daily, forKey: .daily) }
        if !backlog.isEmpty { try c.encode(backlog, forKey: .backlog) }
        if !dailyHistory.isEmpty { try c.encode(dailyHistory, forKey: .dailyHistory) }
        if !birthdays.isEmpty { try c.encode(birthdays, forKey: .birthdays) }
        if !notes.isEmpty { try c.encode(notes, forKey: .notes) }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        settings = try c.decode(AppSettings.self, forKey: .settings)
        days = try c.decode([String: [TaskItem]].self, forKey: .days)
        daily = try c.decodeIfPresent([TaskItem].self, forKey: .daily) ?? []
        backlog = try c.decodeIfPresent([TaskItem].self, forKey: .backlog) ?? []
        dailyHistory = try c.decodeIfPresent([String: [String]].self, forKey: .dailyHistory) ?? [:]
        birthdays = try c.decodeIfPresent([Birthday].self, forKey: .birthdays) ?? []
        notes = try c.decodeIfPresent([String: String].self, forKey: .notes) ?? [:]
    }

    static func decode(_ bytes: Data) -> CalendarData? {
        guard var data = try? JSONDecoder().decode(CalendarData.self, from: bytes) else { return nil }
        func unique(_ tasks: [TaskItem]) -> Bool { Set(tasks.map(\.id)).count == tasks.count }
        guard unique(data.daily), unique(data.backlog),
              data.days.values.allSatisfy(unique),
              data.dailyHistory.values.allSatisfy({ $0.allSatisfy { UUID(uuidString: $0) != nil } })
        else { return nil }
        for i in data.daily.indices { data.daily[i].done = false }
        data.days = data.days.filter { !$0.value.isEmpty }
        data.dailyHistory = data.dailyHistory.reduce(into: [:]) { acc, pair in
            var seen: Set<String> = []
            let normalized = pair.value.compactMap { UUID(uuidString: $0)?.uuidString }.filter { seen.insert($0).inserted }
            if !normalized.isEmpty { acc[pair.key] = normalized }
        }
        data.notes = data.notes.reduce(into: [:]) { acc, pair in
            let trimmed = pair.value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { acc[pair.key] = trimmed }
        }
        return data
    }

    func encode() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }
}
