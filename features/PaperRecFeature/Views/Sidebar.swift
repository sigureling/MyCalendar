import SwiftUI
import NotesFeature

enum SidebarMode: Hashable { case notes, papers }

struct Sidebar: View {
    @Environment(\.paperTheme) private var theme
    let library: Library
    let notes: Notes
    @Binding var scope: Scope?
    @Binding var mode: SidebarMode
    let send: (Command) -> Void
    @State private var expanded: Set<String> = []
    @State private var dropTarget: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: PaperStyle.s2) {
                Spacer()
                if mode == .papers {
                    Button { send(.importPDFs) } label: { Image(systemName: "square.and.arrow.down") }
                        .buttonStyle(.borderless).help("导入 PDF…")
                    Button { send(.newCollection(parent: nil)) } label: { Image(systemName: "folder.badge.plus") }
                        .buttonStyle(.borderless).help("新建顶层分类")
                } else {
                    Button { if let path = notes.create(in: "") { scope = .note(path) } } label: { Image(systemName: "square.and.pencil") }
                        .buttonStyle(.borderless).help("新建页面")
                }
            }
            .foregroundStyle(theme.secondaryInk)
            .frame(height: PaperStyle.titlebar).padding(.horizontal, PaperStyle.s3)
            Picker("", selection: $mode) {
                Text("笔记").tag(SidebarMode.notes)
                Text("论文").tag(SidebarMode.papers)
            }
            .pickerStyle(.segmented).labelsHidden().padding(.horizontal, PaperStyle.s3).padding(.bottom, PaperStyle.s2)
            List(selection: $scope) {
                if mode == .notes {
                    let activeNote: String? = if case .note(let path) = scope { path } else { nil }
                    NotesSection(notes: notes, active: activeNote, style: theme.note, tag: Scope.note) { path in
                        scope = path.map(Scope.note)
                    }
                } else {
                    papers
                }
            }
            .listStyle(.sidebar).scrollContentBackground(.hidden)
        }
        .background(theme.shelf).onAppear(perform: reveal).onChange(of: scope) { _, _ in reveal() }
        .onChange(of: library.roots) { _, _ in reveal() }
    }

    @ViewBuilder private var papers: some View {
        Section("发现") {
            SidebarRow(icon: "sparkles", title: "今日推荐").tag(Scope.recommend)
            ForEach(OnlineSite.all) { site in
                SidebarRow(icon: site.icon, title: site.id == "arxiv" ? "arXiv 原站" : site.name).tag(Scope.online(site))
            }
        }
        Section("分类") {
            ForEach(library.rows(expanded: expanded), id: \.key) { row in
                if let folder = library.folders[row.key] {
                    SidebarFolderRow(folder: folder, row: row, isExpanded: expanded.contains(row.key), isDrop: dropTarget == folder.id,
                              toggle: { toggle(row.key) }, rename: { send(.rename(folder.id)) })
                        .tag(Scope.folder(folder.id))
                        .dropDestination(for: String.self) { items, _ in
                            let keys = items.filter { !$0.hasPrefix("note:") }.flatMap { $0.split(separator: "\n").map(String.init) }.filter { !$0.isEmpty }
                            guard !keys.isEmpty else { return false }
                            let from: String? = if case .folder(let current) = scope, current != folder.id { current } else { nil }
                            send(.dropItems(keys, to: folder.id, from: from))
                            return true
                        } isTargeted: { targeted in
                            dropTarget = targeted ? folder.id : (dropTarget == folder.id ? nil : dropTarget)
                        }
                }
            }
        }
    }

    private func reveal() {
        guard case .folder(let key) = scope else { return }
        var next = library.folders[key]?.parent
        while let current = next, expanded.insert(current).inserted { next = library.folders[current]?.parent }
    }

    private func toggle(_ key: String) {
        withAnimation(.easeOut(duration: 0.15)) {
            if expanded.contains(key) { expanded.remove(key) } else { expanded.insert(key) }
        }
    }
}

private struct SidebarFolderRow: View {
    @Environment(\.paperTheme) private var theme
    let folder: LibraryFolder
    let row: Library.Row
    let isExpanded: Bool
    let isDrop: Bool
    let toggle: () -> Void
    let rename: () -> Void
    @State private var hovering = false

    var body: some View {
        let corner = theme.radius == 0 ? 0 : min(theme.radius, 5)
        HStack(spacing: 6) {
            Button(action: toggle) {
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundStyle(theme.secondaryInk)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0)).frame(width: 12, height: 16).contentShape(Rectangle())
            }
            .buttonStyle(.plain).opacity(row.hasChildren ? 1 : 0).disabled(!row.hasChildren)
            BranchDot(path: folder.path)
            Text(Naming.leaf(folder.name)).foregroundStyle(theme.ink).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: PaperStyle.s1)
            Count(value: folder.total).help(folder.total == folder.direct ? "\(folder.direct) 篇" : "直接放在这里 \(folder.direct) 篇，含子分类共 \(folder.total) 篇")
        }
        .padding(.leading, CGFloat(row.depth) * 14).padding(.vertical, 1)
        .background(isDrop ? theme.wash : (hovering ? theme.hoverWash : .clear), in: RoundedRectangle(cornerRadius: corner))
        .overlay {
            if isDrop {
                RoundedRectangle(cornerRadius: corner).strokeBorder(theme.accent, lineWidth: theme.borderWidth)
            }
        }
        .onHover { hovering = $0 }
        .onTapGesture(count: 2, perform: rename)
        .help(Naming.trail(folder.path))
    }
}

struct SidebarRow: View {
    @Environment(\.paperTheme) private var theme
    let icon: String, title: String

    var body: some View {
        Label { Text(title).foregroundStyle(theme.ink) } icon: { Image(systemName: icon).foregroundStyle(theme.accent).frame(width: 18) }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Count: View {
    @Environment(\.paperTheme) private var theme
    let value: Int
    var body: some View {
        if value > 0 { Text(value.formatted()).font(theme.monoCaptionFont).foregroundStyle(theme.secondaryInk) }
    }
}
