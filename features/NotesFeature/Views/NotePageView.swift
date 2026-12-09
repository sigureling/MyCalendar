import SwiftUI
import AppKit

public struct NotePageView: View {
    let notes: Notes
    let path: String
    let style: NoteStyle
    let open: (String) -> Void
    let read: (URL, String) -> Void
    @State private var title = ""
    @FocusState private var editingTitle: Bool

    public init(notes: Notes, path: String, style: NoteStyle, open: @escaping (String) -> Void, read: @escaping (URL, String) -> Void) {
        self.notes = notes; self.path = path; self.style = style; self.open = open; self.read = read
    }

    public var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                TextField("无标题", text: $title)
                    .textFieldStyle(.plain)
                    .font(Font(style.font(size: 32, weight: style.borderWidth > 1 ? .heavy : .bold)))
                    .foregroundStyle(Color(nsColor: style.ink))
                    .focused($editingTitle)
                    .onSubmit {
                        commitTitle()
                        editingTitle = false
                    }
                    .onChange(of: editingTitle) { _, now in if !now { commitTitle() } }
                    .padding(.horizontal, max(60, (geo.size.width - 760) / 2))
                    .padding(.top, 44).padding(.bottom, 4)
                EditorView(notes: notes, path: path, style: style, open: open, read: read)
            }
        }
        .background(Color(nsColor: style.paper))
        .onAppear { syncTitle(for: path) }
        .onChange(of: path) { _, now in syncTitle(for: now) }
    }

    private func syncTitle(for current: String) {
        title = PageTree.name(current)
        let shouldFocus = notes.newlyCreated == current
        notes.newlyCreated = nil
        if shouldFocus { Task { @MainActor in editingTitle = true } }
    }

    private func commitTitle() {
        let renamed = notes.rename(path, to: title)
        if renamed != path { open(renamed) } else { title = PageTree.name(path) }
    }
}

private struct EditorView: NSViewRepresentable {
    let notes: Notes
    let path: String
    let style: NoteStyle
    let open: (String) -> Void
    let read: (URL, String) -> Void

    @MainActor
    final class Coordinator {
        let notes: Notes
        var path: String
        var style: NoteStyle
        var open: (String) -> Void
        var read: (URL, String) -> Void

        init(notes: Notes, path: String, style: NoteStyle, open: @escaping (String) -> Void, read: @escaping (URL, String) -> Void) {
            self.notes = notes; self.path = path; self.style = style; self.open = open; self.read = read
        }
    }

    func makeNSView(context: Context) -> NSScrollView {
        let coord = context.coordinator
        let store = notes.store
        let text = BlockTextView(render: Render(style: style, resolve: { store.resolve($0, from: coord.path) }))
        let scroll = NSScrollView()
        scroll.documentView = text
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        text.minSize = NSSize(width: 0, height: 0)
        text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        text.load(store.load(coord.path))
        text.onChange = { [weak text, notes] in
            let current = coord.path
            notes.edited(current) { text?.blocks ?? store.load(current) }
        }
        text.onOpenPDF = { url, title in coord.read(url, title) }
        text.onOpenPage = { link in
            if let target = store.page(at: link, from: coord.path) { notes.flush(); notes.reveal(target); coord.open(target) }
        }
        text.importFile = { store.importAsset($0, for: coord.path) }
        text.importPNG = { store.importAsset(png: $0, for: coord.path) }
        text.newChildPage = { [notes] in
            let current = coord.path
            guard let child = notes.create(in: current) else { return nil }
            notes.newlyCreated = nil
            return (store.link(to: child, from: current), PageTree.name(child))
        }
        return scroll
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        let coord = context.coordinator
        coord.open = open
        coord.read = read
        guard let text = nsView.documentView as? BlockTextView else { return }
        if coord.style != style {
            coord.style = style
            text.applyStyle(style)
        }
        if coord.path != path {
            let renamedInPlace = notes.lastRename.map {
                PageTree.isInside(coord.path, $0.from) && path == $0.to + coord.path.dropFirst($0.from.count)
            } ?? false
            if renamedInPlace {
                notes.lastRename = nil
                coord.path = path
            } else {
                notes.flush()
                text.dismissPanels()
                coord.path = path
                text.load(notes.store.load(path))
                nsView.contentView.scroll(to: .zero)
                nsView.reflectScrolledClipView(nsView.contentView)
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(notes: notes, path: path, style: style, open: open, read: read) }

    static func dismantleNSView(_ nsView: NSScrollView, coordinator: Coordinator) {
        MainActor.assumeIsolated {
            (nsView.documentView as? BlockTextView)?.dismissPanels()
            coordinator.notes.flush()
        }
    }
}
