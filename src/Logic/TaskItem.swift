import Foundation

struct TaskItem: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var text: String
    var done = false
    var created: String? = nil
    var requirement: String? = nil

    var title: String { text.isEmpty ? "未命名" : text }
}

extension TaskItem {
    enum CodingKeys: String, CodingKey { case id, text, done, created, requirement }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        text = try c.decode(String.self, forKey: .text)
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        created = try c.decodeIfPresent(String.self, forKey: .created)
        requirement = try c.decodeIfPresent(String.self, forKey: .requirement)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(text, forKey: .text)
        if done { try c.encode(true, forKey: .done) }
        try c.encodeIfPresent(created, forKey: .created)
        try c.encodeIfPresent(requirement, forKey: .requirement)
    }
}
