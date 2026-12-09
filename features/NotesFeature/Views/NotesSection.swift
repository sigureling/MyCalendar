import SwiftUI
import UniformTypeIdentifiers

public struct NotesSection<Tag: Hashable>: View {
    let notes: Notes
    let active: String?
    let style: NoteStyle
    let tag: (String) -> Tag
    let open: (String?) -> Void
    @State private var dropTarget: String?
    @State private var headerDrop = false
    @State private var deleting: String?

    public init(notes: Notes, active: String?, style: NoteStyle,
                tag: @escaping (String) -> Tag, open: @escaping (String?) -> Void) {
        self.notes = notes; self.active = active; self.style = style; self.tag = tag; self.open = open
    }

    public var body: some View {
        let rows = notes.store.tree.rows(expanded: notes.expanded)
        let corner = style.radius == 0 ? 0 : min(style.radius, 5)
        Section {
            ForEach(rows, id: \.path) { row in
                NoteRow(notes: notes, active: active, style: style, row: row, isDrop: dropTarget == row.path, open: open, delete: { deleting = row.path })
                    .tag(tag(row.path))
                    .draggable("note:" + row.path)
                    .dropDestination(for: String.self) { items, _ in
                        drop(items, into: row.path, before: nil)
                    } isTargeted: { dropTarget = $0 ? row.path : (dropTarget == row.path ? nil : dropTarget) }
            }
            .onInsert(of: [.utf8PlainText]) { index, providers in
                let below = rows.indices.contains(index) ? rows[index].path : nil
                load(providers) { items in _ = drop(items, into: below.map(PageTree.parent) ?? "", before: below) }
            }
        } header: {
            HStack {
                Text("页面").foregroundStyle(Color(nsColor: style.ink).opacity(0.65))
                Spacer()
                Button { if let path = notes.create(in: "") { open(path) } } label: { Image(systemName: "plus") }
                    .buttonStyle(.borderless).foregroundStyle(Color(nsColor: style.ink).opacity(0.75)).help("新建页面")
            }
            .padding(.horizontal, 4).padding(.vertical, 2)
            .background(headerDrop ? Color(nsColor: style.accentWash) : .clear, in: RoundedRectangle(cornerRadius: corner))
            .overlay {
                if headerDrop {
                    RoundedRectangle(cornerRadius: corner).strokeBorder(Color(nsColor: style.accent), lineWidth: style.borderWidth)
                }
            }
            .dropDestination(for: String.self) { items, _ in drop(items, into: "", before: nil) } isTargeted: { headerDrop = $0 }
        }
        .confirmationDialog("把“\(deleting.map(PageTree.name) ?? "")”移到废纸篓？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("移到废纸篓", role: .destructive) {
                if let path = deleting {
                    let affected = active.map { PageTree.isInside($0, path) } ?? false
                    notes.delete(path)
                    if affected {
                        let next = notes.store.tree.rows(expanded: notes.expanded).first?.path ?? notes.store.tree.kids("").first
                        open(next)
                    }
                }
            }
        } message: { Text("子页面一并移走，可在废纸篓里找回。") }
    }

    private func drop(_ items: [String], into parent: String, before: String?) -> Bool {
        let paths = items.filter { $0.hasPrefix("note:") }.map { String($0.dropFirst(5)) }
        guard !paths.isEmpty else { return false }
        for path in paths where before != path {
            if let moved = notes.move(path, into: parent, before: before),
               let active, PageTree.isInside(active, path) {
                let remapped = moved + active.dropFirst(path.count)
                if remapped != active { open(remapped) }
            }
        }
        return true
    }

    private func load(_ providers: [NSItemProvider], _ done: @escaping @MainActor ([String]) -> Void) {
        for provider in providers {
            _ = provider.loadObject(ofClass: String.self) { value, _ in
                guard let value else { return }
                Task { @MainActor in done([value]) }
            }
        }
    }
}

private struct NoteRow: View {
    let notes: Notes
    let active: String?
    let style: NoteStyle
    let row: PageTree.Row
    let isDrop: Bool
    let open: (String?) -> Void
    let delete: () -> Void
    @State private var hovering = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        let corner = style.radius == 0 ? 0 : min(style.radius, 5)
        HStack(spacing: 5) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) { notes.expanded.formSymmetricDifference([row.path]) }
            } label: {
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundStyle(Color(nsColor: style.faint))
                    .rotationEffect(.degrees(notes.expanded.contains(row.path) ? 90 : 0)).frame(width: 12, height: 16).contentShape(Rectangle())
            }
            .buttonStyle(.plain).opacity(row.hasChildren ? 1 : 0).disabled(!row.hasChildren)
            Image(systemName: "doc.text").foregroundStyle(Color(nsColor: style.faint)).font(.system(size: 12))
            if notes.renaming == row.path {
                TextField("", text: $draft).textFieldStyle(.plain).foregroundStyle(Color(nsColor: style.ink)).focused($focused)
                    .onAppear { draft = PageTree.name(row.path); focused = true }
                    .onSubmit(commit)
                    .onExitCommand { notes.renaming = nil }
                    .onChange(of: focused) { _, now in if !now { commit() } }
            } else {
                Text(PageTree.name(row.path)).foregroundStyle(Color(nsColor: style.ink)).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 4)
            if hovering, notes.renaming != row.path {
                Button { if let path = notes.create(in: row.path) { open(path) } } label: { Image(systemName: "plus") }
                    .buttonStyle(.borderless).foregroundStyle(Color(nsColor: style.faint)).help("新建子页面")
                Button(action: delete) { Image(systemName: "trash") }
                    .buttonStyle(.borderless).foregroundStyle(Color(nsColor: style.faint)).help("移到废纸篓")
            }
        }
        .font(.system(size: 13))
        .padding(.leading, CGFloat(row.depth) * 14).padding(.vertical, 1)
        .background(isDrop ? Color(nsColor: style.accentWash) : (hovering ? Color(nsColor: style.wash) : .clear),
                    in: RoundedRectangle(cornerRadius: corner))
        .overlay {
            if isDrop {
                RoundedRectangle(cornerRadius: corner).strokeBorder(Color(nsColor: style.accent), lineWidth: style.borderWidth)
            }
        }
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { notes.renaming = row.path }
    }

    private func commit() {
        guard notes.renaming == row.path else { return }
        notes.renaming = nil
        let renamed = notes.rename(row.path, to: draft)
        guard renamed != row.path, let active, PageTree.isInside(active, row.path) else { return }
        open(renamed + active.dropFirst(row.path.count))
    }
}
