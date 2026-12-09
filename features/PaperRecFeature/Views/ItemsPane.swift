import SwiftUI

struct ItemsPane: View {
    @Environment(\.paperTheme) private var theme
    @ObservedObject var client: PaperRecClient
    let library: Library
    let profile: LibraryProfile
    let scope: Scope
    let send: (Command) -> Void
    @State private var selection = Set<String>()

    var body: some View {
        VStack(spacing: 0) {
            header
            if let error = client.error {
                PaperErrorStrip(message: error, retry: client.ready ? nil : { client.retry() }, dismiss: { client.error = nil })
            }
            table
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: scope) { _, _ in selection = [] }
        .onChange(of: library.items) { _, _ in selection.formIntersection(rows.map(\.id)) }
    }

    private var rows: [LibraryItem] { library.items(in: scope) }

    private var header: some View {
        HStack(alignment: .center, spacing: PaperStyle.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(folder.map { Naming.leaf($0.name) } ?? "").font(theme.titleFont).foregroundStyle(theme.ink).lineLimit(1)
                Text(subtitle).font(theme.captionFont).foregroundStyle(theme.secondaryInk).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: PaperStyle.s4)
            if selection.isEmpty { folderActions } else { itemActions }
        }
        .buttonStyle(.bordered).controlSize(.regular).paneHeader(theme)
    }

    private var folder: LibraryFolder? { folderKey.flatMap { library.folders[$0] } }

    private var subtitle: String {
        guard let folder else { return "" }
        let count = folder.total > folder.direct ? "\(folder.direct) 篇 · 含子分类 \(folder.total) 篇" : "\(folder.direct) 篇"
        return folder.path.contains("/") ? Naming.trail(folder.path) + "  ·  " + count : count
    }

    @ViewBuilder private var table: some View {
        if rows.isEmpty {
            ContentUnavailableView("这里还没有文献", systemImage: "doc.text")
        } else {
            Table(of: LibraryItem.self, selection: $selection) {
                TableColumn("标题") { item in
                    Text(item.title).font(theme.paperTitleFont).lineLimit(1).truncationMode(.tail).help(item.title)
                }
                .width(min: 240, ideal: 420)
                TableColumn("作者") { Text($0.firstAuthor).foregroundStyle(theme.secondaryInk).lineLimit(1) }
                    .width(min: 80, ideal: 150, max: 220)
                TableColumn("年份") { Text($0.yearText).monospacedDigit().foregroundStyle(theme.secondaryInk) }
                    .width(min: 44, ideal: 52, max: 64)
                TableColumn("分类") { item in FolderChips(item: item, library: library, current: scope) }
                    .width(min: 120, ideal: 200)
                TableColumn("PDF") { item in
                    Image(systemName: item.hasPDF ? "paperclip" : "minus").foregroundStyle(item.hasPDF ? theme.secondaryInk : theme.secondaryInk.opacity(0.35))
                        .help(item.hasPDF ? "有 PDF" : "没有 PDF")
                }
                .width(34)
                TableColumn("添加于") { Text($0.addedDay).monospacedDigit().foregroundStyle(theme.secondaryInk) }
                    .width(min: 90, ideal: 96, max: 110)
            } rows: {
                ForEach(rows) { item in
                    TableRow(item).draggable(dragPayload(for: item))
                }
            }
            .tableStyle(.inset(alternatesRowBackgrounds: false)).scrollContentBackground(.hidden).font(theme.bodyFont).contextMenu(forSelectionType: String.self) { _ in
            } primaryAction: { keys in
                if let item = keys.first.flatMap({ key in rows.first { $0.id == key } }), let path = item.pdfPath {
                    send(.readPDF(URL(fileURLWithPath: path), title: item.title))
                }
            }
        }
    }

    private func dragPayload(for item: LibraryItem) -> String {
        if selection.contains(item.id), selection.count > 1 {
            return rows.map(\.id).filter(selection.contains).joined(separator: "\n")
        }
        return item.id
    }

    private var folderKey: String? { if case .folder(let key) = scope { key } else { nil } }

    @ViewBuilder private var folderActions: some View {
        if let key = folderKey {
            Button { send(.newCollection(parent: key)) } label: { Image(systemName: "folder.badge.plus") }.help("新建子分类")
            Button { send(.rename(key)) } label: { Image(systemName: "pencil") }.help("重命名分类")
            Button { send(.moveCollection(key)) } label: { Image(systemName: "folder") }.help("移到…")
            Button { send(.merge(key)) } label: { Image(systemName: "arrow.triangle.merge") }.help("合并到…")
            Button { send(.trashCollections([key])) } label: { Image(systemName: "trash") }.help("分类移入回收站")
        }
    }

    @ViewBuilder private var itemActions: some View {
        let ordered = rows.filter { selection.contains($0.id) }
        let itemIDs = ordered.map(\.id)
        Text("已选 \(ordered.count) 篇")
            .font(theme.monoCaptionFont)
            .foregroundStyle(theme.accent)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(theme.wash, in: RoundedRectangle(cornerRadius: theme.radius == 0 ? 0 : min(theme.radius, 5)))
        if ordered.count == 1, let item = ordered.first {
            ForEach(profile.suggestFolders(title: item.title, authors: item.authors, excluding: Set(item.collections), limit: 2)) { match in
                Button { send(.dropItems([item.id], to: match.folderID, from: folderKey)) } label: {
                    Label(match.name, systemImage: "sparkles")
                }
                .help("智能归入“\(match.name)”")
            }
        }
        Button { send(.addItems(itemIDs)) } label: { Image(systemName: "folder.badge.plus") }.help("添加到分类…")
        if let key = folderKey {
            Button { send(.moveItems(itemIDs, from: key)) } label: { Image(systemName: "folder") }.help("移到分类…")
            Button { send(.removeItems(itemIDs, from: key)) } label: { Image(systemName: "folder.badge.minus") }
                .keyboardShortcut(.delete, modifiers: .command).help("移出当前分类（⌘⌫）")
        }
        Button { send(.trashItems(itemIDs)) } label: { Image(systemName: "trash") }.help("文献移入回收站")
    }
}

private struct FolderChips: View {
    @Environment(\.paperTheme) private var theme
    let item: LibraryItem, library: Library, current: Scope
    var body: some View {
        let keys = item.collections.filter { library.folders[$0] != nil && current != .folder($0) }
        HStack(spacing: PaperStyle.s2) {
            ForEach(keys.prefix(3), id: \.self) { key in
                if let folder = library.folders[key] {
                    HStack(spacing: PaperStyle.s1) { BranchDot(path: folder.path); Text(Naming.leaf(folder.name)).lineLimit(1) }
                }
            }
            if keys.count > 3 { Text("+\(keys.count - 3)").foregroundStyle(theme.secondaryInk.opacity(0.65)) }
        }
        .font(theme.captionFont).foregroundStyle(theme.secondaryInk).help(keys.compactMap { library.folders[$0].map { Naming.trail($0.path) } }.joined(separator: "\n"))
    }
}
