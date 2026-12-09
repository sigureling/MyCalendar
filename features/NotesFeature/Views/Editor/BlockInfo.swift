import AppKit

public struct NoteStyle: Equatable, @unchecked Sendable {
    public let ink: NSColor
    public let accent: NSColor
    public let paper: NSColor
    public let card: NSColor
    public let isDark: Bool
    public let fontDesign: NSFontDescriptor.SystemDesign
    public let radius: CGFloat
    public let borderWidth: CGFloat

    public init(ink: NSColor, accent: NSColor, paper: NSColor, card: NSColor, isDark: Bool,
                fontDesign: NSFontDescriptor.SystemDesign = .default, radius: CGFloat = 6, borderWidth: CGFloat = 1) {
        self.ink = ink; self.accent = accent; self.paper = paper; self.card = card; self.isDark = isDark
        self.fontDesign = fontDesign; self.radius = radius; self.borderWidth = borderWidth
    }

    static let plain = NoteStyle(ink: .labelColor, accent: .controlAccentColor, paper: .textBackgroundColor, card: .controlBackgroundColor, isDark: false)

    var faint: NSColor { ink.withAlphaComponent(0.45) }
    var wash: NSColor { ink.withAlphaComponent(isDark ? 0.10 : 0.055) }
    var codeWash: NSColor { ink.withAlphaComponent(isDark ? 0.14 : 0.07) }
    var line: NSColor { ink.withAlphaComponent(borderWidth > 1 ? 0.85 : (isDark ? 0.16 : 0.12)) }
    var accentWash: NSColor { accent.withAlphaComponent(isDark ? 0.22 : 0.12) }

    func font(size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard fontDesign != .default, let descriptor = base.fontDescriptor.withDesign(fontDesign) else { return base }
        return NSFont(descriptor: descriptor, size: size) ?? base
    }
}

final class BlockInfo: NSObject {
    let id: UUID
    let kind: Kind
    let depth: Int
    let hidden: [Block]

    init(_ kind: Kind, depth: Int, hidden: [Block] = [], id: UUID = UUID()) {
        self.kind = kind; self.depth = depth; self.hidden = hidden; self.id = id
    }

    func with(kind: Kind? = nil, depth: Int? = nil, hidden: [Block]? = nil, fresh: Bool = false) -> BlockInfo {
        BlockInfo(kind ?? self.kind, depth: depth ?? self.depth, hidden: hidden ?? self.hidden, id: fresh ? UUID() : id)
    }

    var continuation: Kind {
        switch kind {
        case .bullet, .numbered: kind
        case .todo: .todo(false)
        default: .paragraph
        }
    }
}

extension NSAttributedString.Key {
    static let noteBlock = NSAttributedString.Key("noteBlock")
    static let noteMarks = NSAttributedString.Key("noteMarks")
}

func marks(_ value: Any?) -> Set<Mark> {
    Set(((value as? String) ?? "").split(separator: ",").compactMap { Mark(rawValue: String($0)) })
}

func encode(_ marks: Set<Mark>) -> String? {
    marks.isEmpty ? nil : marks.map(\.rawValue).sorted().joined(separator: ",")
}

extension Kind {
    var isMultiParagraph: Bool {
        switch self {
        case .code, .table: true
        default: false
        }
    }

    var isCode: Bool {
        if case .code = self { return true }
        return false
    }

    var isAttachment: Bool {
        switch self {
        case .divider, .image, .pdf: true
        default: false
        }
    }
}

enum Metrics {
    static let indent: CGFloat = 26
    static let gutter: CGFloat = 60
    static let bodySize: CGFloat = 15.5
}
