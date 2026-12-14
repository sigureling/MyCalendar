import Foundation

enum JSONValue: Encodable, Sendable, Equatable {
    case object([String: JSONValue]), array([JSONValue]), string(String), number(Double), null

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .object(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .string(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .null: try c.encodeNil()
        }
    }

    subscript(_ key: String) -> JSONValue {
        get { if case .object(let v) = self { v[key] ?? .null } else { .null } }
        set { var v = object; v[key] = newValue; self = .object(v) }
    }

    var object: [String: JSONValue] { if case .object(let v) = self { v } else { [:] } }
    var string: String { if case .string(let v) = self { v } else { "" } }
    var array: [JSONValue] { if case .array(let v) = self { v } else { [] } }
    var int: Int { if case .number(let v) = self { Int(v) } else { 0 } }
    var strings: [String] { array.map(\.string) }

    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
        return (try? String(data: encoder.encode(self), encoding: .utf8)) ?? "null"
    }

    var nonEmpty: String? { if case .string(let v) = self, !v.isEmpty { v } else { nil } }

    static func strings(_ values: [String]) -> JSONValue { .array(values.map { .string($0) }) }
    static func int(_ value: Int?) -> JSONValue { value.map { .number(Double($0)) } ?? .null }
}

extension JSONValue: ExpressibleByStringLiteral, ExpressibleByIntegerLiteral,
                     ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral {
    init(stringLiteral value: String) { self = .string(value) }
    init(integerLiteral value: Int) { self = .number(Double(value)) }
    init(arrayLiteral elements: JSONValue...) { self = .array(elements) }
    init(dictionaryLiteral elements: (String, JSONValue)...) {
        self = .object(Dictionary(elements, uniquingKeysWith: { _, last in last }))
    }
}
