import Foundation

public enum Mark: String, Hashable, Sendable, CaseIterable {
    case bold, italic, underline, strike, code
}

public struct Run: Equatable, Sendable {
    public var text: String
    public var marks: Set<Mark> = []
    public var link: String?

    public init(_ text: String, marks: Set<Mark> = [], link: String? = nil) {
        self.text = text; self.marks = marks; self.link = link
    }
}

public struct InlineText: Equatable, Sendable {
    public var runs: [Run]

    public init(_ runs: [Run] = []) { self.runs = Self.merged(runs) }
    public init(plain: String) { self.init(plain.isEmpty ? [] : [Run(plain)]) }

    public var plain: String { runs.map(\.text).joined() }

    static func merged(_ runs: [Run]) -> [Run] {
        runs.reduce(into: []) { out, run in
            guard !run.text.isEmpty else { return }
            if let last = out.last, last.marks == run.marks, last.link == run.link { out[out.count - 1].text += run.text } else { out.append(run) }
        }
    }
}

public enum Kind: Equatable, Sendable {
    case paragraph, heading(Int), bullet, numbered, todo(Bool), toggle(open: Bool), quote, callout(String), code(String), divider
    case image(String), pdf(String), page(String), table([[InlineText]])

    public var isList: Bool {
        switch self {
        case .bullet, .numbered, .todo: true
        default: false
        }
    }

    public var hasText: Bool {
        switch self {
        case .divider, .image, .table: false
        default: true
        }
    }
}

public struct Block: Equatable, Sendable {
    public var kind: Kind
    public var text: InlineText
    public var children: [Block]

    public init(_ kind: Kind, _ text: InlineText = InlineText(), children: [Block] = []) {
        self.kind = kind; self.text = text; self.children = children
    }
}
