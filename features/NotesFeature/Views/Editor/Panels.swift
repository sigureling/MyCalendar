import AppKit
import SwiftUI

@MainActor
final class FloatingPanel: NSPanel {
    init<Content: View>(_ content: Content) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        hasShadow = true
        backgroundColor = .clear
        isOpaque = false
        becomesKeyOnlyIfNeeded = true
        contentView = NSHostingView(rootView: content)
    }

    override var canBecomeKey: Bool { false }

    func show(below anchor: NSRect, above: Bool = false, in parent: NSWindow) {
        guard let host = contentView else { return }
        let size = host.fittingSize
        var x = anchor.minX
        var y = above ? anchor.maxY + 6 : anchor.minY - size.height - 4
        let bounds = parent.screen?.visibleFrame ?? parent.frame
        if !above, y < bounds.minY + 8 {
            y = anchor.maxY + 6
        } else if above, y + size.height > bounds.maxY - 8 {
            y = anchor.minY - size.height - 4
        }
        x = max(bounds.minX + 8, min(x, bounds.maxX - size.width - 8))
        y = max(bounds.minY + 8, min(y, bounds.maxY - size.height - 8))
        setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: true)
        if self.parent !== parent { parent.addChildWindow(self, ordered: .above) }
        orderFront(nil)
    }

    func hide() {
        parent?.removeChildWindow(self)
        orderOut(nil)
    }
}

struct SlashItem: Identifiable, Equatable {
    enum Action: Equatable { case kind(Kind), image, pdf, page }
    let title: String, keys: String, icon: String, action: Action
    var id: String { title }

    static let all: [SlashItem] = [
        SlashItem(title: "文本", keys: "text p wenben", icon: "textformat", action: .kind(.paragraph)),
        SlashItem(title: "标题 1", keys: "h1 heading biaoti", icon: "textformat.size.larger", action: .kind(.heading(1))),
        SlashItem(title: "标题 2", keys: "h2 heading biaoti", icon: "textformat.size", action: .kind(.heading(2))),
        SlashItem(title: "标题 3", keys: "h3 heading biaoti", icon: "textformat.size.smaller", action: .kind(.heading(3))),
        SlashItem(title: "无序列表", keys: "bullet list ul liebiao", icon: "list.bullet", action: .kind(.bullet)),
        SlashItem(title: "有序列表", keys: "numbered list ol liebiao", icon: "list.number", action: .kind(.numbered)),
        SlashItem(title: "待办", keys: "todo check daiban", icon: "checkmark.square", action: .kind(.todo(false))),
        SlashItem(title: "折叠", keys: "toggle zhedie", icon: "chevron.right.square", action: .kind(.toggle(open: true))),
        SlashItem(title: "引用", keys: "quote yinyong", icon: "text.quote", action: .kind(.quote)),
        SlashItem(title: "提示", keys: "callout tishi", icon: "lightbulb", action: .kind(.callout("💡"))),
        SlashItem(title: "代码", keys: "code daima", icon: "chevron.left.forwardslash.chevron.right", action: .kind(.code(""))),
        SlashItem(title: "分割线", keys: "divider hr fengexian", icon: "minus", action: .kind(.divider)),
        SlashItem(title: "表格", keys: "table biaoge", icon: "tablecells", action: .kind(.table([]))),
        SlashItem(title: "图片", keys: "image picture tupian", icon: "photo", action: .image),
        SlashItem(title: "PDF", keys: "pdf file wenjian", icon: "doc.richtext", action: .pdf),
        SlashItem(title: "页面", keys: "page subpage yemian", icon: "doc.text", action: .page),
    ]

    static func matching(_ query: String) -> [SlashItem] {
        let q = query.lowercased()
        return q.isEmpty ? all : all.filter { $0.title.lowercased().contains(q) || $0.keys.contains(q) }
    }
}

@MainActor
@Observable
final class SlashState {
    var items = SlashItem.all
    var selected = 0
    var style = NoteStyle.plain
}

@MainActor
final class SlashMenu {
    var onChoose: (SlashItem) -> Void = { _ in }
    var onCancelAutoInsert: (Int) -> Void = { _ in }
    private(set) var anchor = 0
    private(set) var isOpen = false
    private var autoInserted = false
    private let state = SlashState()
    private lazy var panel = FloatingPanel(SlashList(state: state) { [weak self] item in self?.onChoose(item) })

    func applyStyle(_ style: NoteStyle) { state.style = style }

    func markAutoInserted() { autoInserted = true }

    func open(at location: Int, in view: BlockTextView, autoInserted: Bool = false) {
        anchor = location
        isOpen = true
        self.autoInserted = autoInserted
        state.items = SlashItem.all
        state.selected = 0
        place(view)
    }

    private func place(_ view: BlockTextView) {
        guard let window = view.window else { return }
        let rect = view.firstRect(forCharacterRange: NSRange(location: anchor, length: 1), actualRange: nil)
        panel.show(below: rect, in: window)
    }

    func track(_ view: BlockTextView) {
        guard isOpen else { return }
        let caret = view.selectedRange().location
        guard caret > anchor, view.paragraph(at: caret).location == view.paragraph(at: anchor).location,
              anchor < view.ns.length, view.ns.character(at: anchor) == 47 else { close(); return }
        let query = view.ns.substring(with: NSRange(location: anchor + 1, length: caret - anchor - 1))
        guard !query.contains(" "), query.count <= 12 else { close(); return }
        state.items = SlashItem.matching(query)
        state.selected = min(state.selected, max(state.items.count - 1, 0))
        if state.items.isEmpty { panel.hide() } else { place(view) }
    }

    func handle(_ selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)): state.selected = (state.selected + 1) % max(state.items.count, 1)
        case #selector(NSResponder.moveUp(_:)): state.selected = (state.selected - 1 + state.items.count) % max(state.items.count, 1)
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)):
            guard state.items.indices.contains(state.selected) else { close(); return false }
            onChoose(state.items[state.selected])
        case #selector(NSResponder.cancelOperation(_:)):
            let removeAt = autoInserted ? anchor : nil
            close()
            if let removeAt { onCancelAutoInsert(removeAt) }
        default: return false
        }
        return true
    }

    func close() {
        isOpen = false
        autoInserted = false
        panel.hide()
    }
}

private struct SlashList: View {
    let state: SlashState
    let choose: (SlashItem) -> Void
    @State private var hovered: Int?

    var body: some View {
        let style = state.style
        let outerRadius = style.radius == 0 ? 0 : max(style.radius, 8)
        let innerRadius = style.radius == 0 ? 0 : min(style.radius, 5)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(state.items.enumerated()), id: \.element.id) { index, item in
                        let isSelected = index == state.selected
                        let isHovered = hovered == index
                        Button { choose(item) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: item.icon)
                                    .foregroundStyle(isSelected ? Color(nsColor: style.accent) : Color(nsColor: style.ink).opacity(0.8))
                                    .frame(width: 26, height: 26)
                                    .background(Color(nsColor: style.paper), in: RoundedRectangle(cornerRadius: innerRadius))
                                    .overlay(RoundedRectangle(cornerRadius: innerRadius).strokeBorder(Color(nsColor: style.line), lineWidth: style.borderWidth > 1 ? 1 : 0.6))
                                Text(item.title).font(.system(size: 13)).foregroundStyle(Color(nsColor: style.ink))
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(isSelected ? Color(nsColor: style.accentWash) : (isHovered ? Color(nsColor: style.wash) : .clear),
                                        in: RoundedRectangle(cornerRadius: innerRadius))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .onHover { hovered = $0 ? index : (hovered == index ? nil : hovered) }
                        .id(item.id)
                    }
                }
                .padding(5)
            }
            .onChange(of: state.selected) { _, index in
                if state.items.indices.contains(index) { proxy.scrollTo(state.items[index].id) }
            }
        }
        .frame(width: 220, height: min(CGFloat(state.items.count) * 33 + 10, 330))
        .background(Color(nsColor: style.card), in: RoundedRectangle(cornerRadius: outerRadius))
        .overlay(RoundedRectangle(cornerRadius: outerRadius).strokeBorder(Color(nsColor: style.line), lineWidth: style.borderWidth))
    }
}

@MainActor
@Observable
final class FormatState {
    var active: Set<Mark> = []
    var hasLink = false
    var style = NoteStyle.plain
}

@MainActor
final class FormatBar {
    var onMark: (Mark) -> Void = { _ in }
    var onLink: () -> Void = {}
    var onTurn: (Kind) -> Void = { _ in }
    private let state = FormatState()
    private(set) var isVisible = false
    private lazy var panel = FloatingPanel(FormatButtons(state: state, mark: { [weak self] in self?.onMark($0) },
                                                         link: { [weak self] in self?.onLink() }, turn: { [weak self] in self?.onTurn($0) }))

    func applyStyle(_ style: NoteStyle) { state.style = style }

    func update(for view: BlockTextView) {
        let sel = view.selectedRange()
        guard sel.length > 0, let window = view.window, window.isKeyWindow, !view.slash.isOpen,
              view.info(at: sel.location)?.kind.isCode == false, let storage = view.textStorage else { hide(); return }
        var common: Set<Mark>?
        storage.enumerateAttribute(.noteMarks, in: sel) { value, _, _ in
            common = common.map { $0.intersection(marks(value)) } ?? marks(value)
        }
        var linked = false
        storage.enumerateAttribute(.link, in: sel) { value, _, stop in
            if let value {
                let text = (value as? URL)?.absoluteString ?? "\(value)"
                if !text.hasPrefix("notepage:") { linked = true; stop.pointee = true }
            }
        }
        state.active = common ?? []
        state.hasLink = linked
        panel.show(below: view.firstRect(forCharacterRange: sel, actualRange: nil), above: true, in: window)
        isVisible = true
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        panel.hide()
    }
}

private struct FormatButtons: View {
    let state: FormatState
    let mark: (Mark) -> Void
    let link: () -> Void
    let turn: (Kind) -> Void
    @State private var hovered: String?

    var body: some View {
        let style = state.style
        let outerRadius = style.radius == 0 ? 0 : max(style.radius, 7)
        let innerRadius = style.radius == 0 ? 0 : min(style.radius, 4)
        HStack(spacing: 2) {
            Menu {
                ForEach(SlashItem.all.prefix(10)) { item in
                    if case .kind(let kind) = item.action { Button(item.title) { turn(kind) } }
                }
            } label: { Text("转换为").font(.system(size: 12)).foregroundStyle(Color(nsColor: style.ink)) }
                .menuStyle(.borderlessButton).fixedSize().padding(.horizontal, 6)
            Rectangle().fill(Color(nsColor: style.line)).frame(width: 1, height: 16)
            button("bold", .bold, "粗体 ⌘B", radius: innerRadius)
            button("italic", .italic, "斜体 ⌘I", radius: innerRadius)
            button("underline", .underline, "下划线 ⌘U", radius: innerRadius)
            button("strikethrough", .strike, "删除线 ⇧⌘S", radius: innerRadius)
            button("chevron.left.forwardslash.chevron.right", .code, "行内代码 ⌘E", radius: innerRadius)
            button("link", "链接 ⌘K", active: state.hasLink, radius: innerRadius, action: link)
        }
        .padding(.horizontal, 5).padding(.vertical, 3)
        .background(Color(nsColor: style.card), in: RoundedRectangle(cornerRadius: outerRadius))
        .overlay(RoundedRectangle(cornerRadius: outerRadius).strokeBorder(Color(nsColor: style.line), lineWidth: style.borderWidth))
    }

    private func button(_ icon: String, _ value: Mark, _ help: String, radius: CGFloat) -> some View {
        button(icon, help, active: state.active.contains(value), radius: radius) { mark(value) }
    }

    private func button(_ icon: String, _ help: String, active: Bool, radius: CGFloat, action: @escaping () -> Void) -> some View {
        let style = state.style
        return Button(action: action) {
            Image(systemName: icon).font(.system(size: 12, weight: .medium)).frame(width: 24, height: 22)
                .foregroundStyle(active ? Color(nsColor: style.accent) : Color(nsColor: style.ink))
                .background(active ? Color(nsColor: style.accentWash) : (hovered == icon ? Color(nsColor: style.wash) : .clear),
                            in: RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? icon : (hovered == icon ? nil : hovered) }
        .help(help)
    }
}

@MainActor
final class BlockHandle: NSView {
    var location = 0
    var style = NoteStyle.plain {
        didSet { needsDisplay = true }
    }
    var onAdd: () -> Void = {}
    var onDrag: (NSEvent) -> Void = { _ in }

    override func draw(_ dirtyRect: NSRect) {
        let color = style.faint
        color.setFill()
        let plus = NSBezierPath()
        plus.move(to: NSPoint(x: 5, y: 11)); plus.line(to: NSPoint(x: 15, y: 11))
        plus.move(to: NSPoint(x: 10, y: 6)); plus.line(to: NSPoint(x: 10, y: 16))
        plus.lineWidth = 1.5; plus.lineCapStyle = .round
        color.setStroke(); plus.stroke()
        for row in 0..<3 {
            for column in 0..<2 {
                NSBezierPath(ovalIn: NSRect(x: 26 + CGFloat(column) * 5, y: 5.5 + CGFloat(row) * 4.5, width: 2.6, height: 2.6)).fill()
            }
        }
    }

    override var isFlipped: Bool { true }

    override func resetCursorRects() {
        addCursorRect(NSRect(x: 0, y: 0, width: 20, height: bounds.height), cursor: .pointingHand)
        addCursorRect(NSRect(x: 20, y: 0, width: max(0, bounds.width - 20), height: bounds.height), cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if point.x < 20 { onAdd() } else { onDrag(event) }
    }
}

@MainActor
final class TableButtons: NSObject {
    var onRow: (Int) -> Void = { _ in }
    var onColumn: (Int) -> Void = { _ in }
    private let row = NSButton(), column = NSButton()
    private var location = 0

    func install(in view: NSView) {
        for (button, action) in [(row, #selector(addRow)), (column, #selector(addColumn))] {
            button.bezelStyle = .smallSquare
            button.isBordered = false
            button.image = NSImage(systemSymbolName: "plus", accessibilityDescription: nil)
            button.wantsLayer = true
            button.target = self
            button.action = action
            button.isHidden = true
            view.addSubview(button)
        }
        row.toolTip = "添加一行"
        column.toolTip = "添加一列"
    }

    func applyStyle(_ style: NoteStyle) {
        let radius = style.radius == 0 ? 0 : min(style.radius, 4)
        for button in [row, column] {
            button.contentTintColor = style.faint
            button.layer?.cornerRadius = radius
            button.layer?.backgroundColor = style.wash.cgColor
            button.layer?.borderColor = style.line.cgColor
            button.layer?.borderWidth = style.borderWidth > 1 ? 1 : 0
        }
    }

    func contains(_ point: NSPoint) -> Bool {
        (!row.isHidden && row.frame.insetBy(dx: -4, dy: -4).contains(point)) ||
        (!column.isHidden && column.frame.insetBy(dx: -4, dy: -4).contains(point))
    }

    func show(around rect: NSRect, location: Int, in view: NSView) {
        self.location = location
        row.frame = NSRect(x: rect.minX, y: rect.maxY + 3, width: rect.width, height: 16)
        column.frame = NSRect(x: rect.maxX + 3, y: rect.minY, width: 16, height: rect.height)
        row.isHidden = false
        column.isHidden = false
    }

    func hide() { row.isHidden = true; column.isHidden = true }

    @objc private func addRow() { onRow(location) }
    @objc private func addColumn() { onColumn(location) }
}
