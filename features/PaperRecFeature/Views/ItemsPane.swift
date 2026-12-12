import SwiftUI
import AppKit

struct ItemsPane: View {
    @Environment(\.paperTheme) private var theme
    @ObservedObject var client: PaperRecClient
    let library: Library
    let profile: LibraryProfile
    let folderKey: String
    let send: (Command) -> Void
    @State private var selection = Set<String>()
    @State private var anchor: String?

    var body: some View {
        VStack(spacing: 0) {
            PaneHeader(title: folder.map { Naming.leaf($0.name) } ?? "", subtitle: subtitle) {
                if selection.isEmpty { folderActions } else { itemActions }
            }
            if let error = client.error {
                PaperErrorStrip(message: error, retry: client.ready ? nil : { client.retry() }, dismiss: { client.error = nil })
            }
            list
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background { shortcuts }
        .onChange(of: folderKey) { _, _ in clearSelection() }
        .onChange(of: library.items) { _, _ in
            selection.formIntersection(rows.map(\.id))
            if let anchor, !selection.contains(anchor) { self.anchor = nil }
        }
    }

    private var rows: [LibraryItem] { library.items(in: .folder(folderKey)) }
    private var folder: LibraryFolder? { library.folders[folderKey] }

    private var subtitle: String {
        guard let folder else { return "" }
        let count = folder.total > folder.direct ? "\(folder.direct) 篇 · 含子分类 \(folder.total) 篇" : "\(folder.direct) 篇"
        return folder.path.contains("/") ? Naming.trail(folder.path) + "  ·  " + count : count
    }

    @ViewBuilder private var list: some View {
        if rows.isEmpty {
            ContentUnavailableView("这里还没有文献", systemImage: "doc.text")
        } else {
            GeometryReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(rows) { item in
                            PaperRow(
                                item: item,
                                library: library,
                                folderKey: folderKey,
                                selected: selection.contains(item.id),
                                onTap: { tap(item) }
                            )
                            .draggable(dragPayload(for: item))
                        }
                    }
                    .padding(.bottom, PaperStyle.s6)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                    .background {
                        Color.clear.contentShape(Rectangle()).onTapGesture(perform: clearSelection)
                    }
                }
            }
        }
    }

    private var shortcuts: some View {
        Group {
            if !rows.isEmpty {
                Button("") {
                    selection = Set(rows.map(\.id))
                    anchor = rows.first?.id
                }
                .keyboardShortcut("a", modifiers: .command)
            }
            if !selection.isEmpty {
                Button("", action: clearSelection)
                    .keyboardShortcut(.escape, modifiers: [])
            }
        }
        .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
    }

    private func clearSelection() {
        selection = []
        anchor = nil
    }

    private func tap(_ item: LibraryItem) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.shift), let anchor,
           let a = rows.firstIndex(where: { $0.id == anchor }),
           let b = rows.firstIndex(where: { $0.id == item.id }) {
            selection = Set(rows[min(a, b)...max(a, b)].map(\.id))
        } else if flags.contains(.command) {
            if selection.contains(item.id) { selection.remove(item.id) } else { selection.insert(item.id) }
            anchor = item.id
        } else {
            selection = [item.id]
            anchor = item.id
            if NSApp.currentEvent?.clickCount == 2, let path = item.pdfPath {
                send(.readPDF(URL(fileURLWithPath: path), title: item.title))
            }
        }
    }

    private func dragPayload(for item: LibraryItem) -> String {
        if selection.contains(item.id), selection.count > 1 {
            return rows.map(\.id).filter(selection.contains).joined(separator: "\n")
        }
        return item.id
    }

    @ViewBuilder private var folderActions: some View {
        PaperIconButton(symbol: "folder.badge.plus", help: "新建子分类") { send(.newCollection(parent: folderKey)) }
        PaperIconButton(symbol: "pencil", help: "重命名分类") { send(.rename(folderKey)) }
        PaperIconButton(symbol: "folder", help: "移到…") { send(.moveCollection(folderKey)) }
        PaperIconButton(symbol: "arrow.triangle.merge", help: "合并到…") { send(.merge(folderKey)) }
        PaperIconButton(symbol: "trash", help: "分类移入回收站", destructive: true) { send(.trashCollections([folderKey])) }
    }

    @ViewBuilder private var itemActions: some View {
        let ordered = rows.filter { selection.contains($0.id) }
        let itemIDs = ordered.map(\.id)
        HStack(spacing: 4) {
            Text("已选 \(ordered.count) 篇")
                .font(theme.monoCaptionFont)
                .foregroundStyle(theme.accent)
            Button(action: clearSelection) {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(theme.accent.opacity(0.8))
            }
            .buttonStyle(.plain).help("取消选择")
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(theme.wash, in: RoundedRectangle(cornerRadius: theme.smallRadius))

        if ordered.count == 1, let item = ordered.first {
            ForEach(profile.suggestFolders(title: item.title, authors: item.authors, excluding: Set(item.collections), limit: 2)) { match in
                Button { send(.dropItems([item.id], to: match.folderID, from: folderKey)) } label: {
                    Label(match.name, systemImage: "sparkles")
                }
                .buttonStyle(PaperButtonStyle(compact: true))
                .help("智能归入“\(match.name)”")
            }
        }
        PaperIconButton(symbol: "folder.badge.plus", help: "添加到分类…") { send(.addItems(itemIDs)) }
        PaperIconButton(symbol: "folder", help: "移到分类…") { send(.moveItems(itemIDs, from: folderKey)) }
        PaperIconButton(symbol: "folder.badge.minus", help: "移出当前分类（⌘⌫）") { send(.removeItems(itemIDs, from: folderKey)) }
            .keyboardShortcut(.delete, modifiers: .command)
        PaperIconButton(symbol: "trash", help: "文献移入回收站", destructive: true) { send(.trashItems(itemIDs)) }
    }
}

private struct PaperRow: View {
    @Environment(\.paperTheme) private var theme
    let item: LibraryItem
    let library: Library
    let folderKey: String
    let selected: Bool
    let onTap: () -> Void
    @State private var hovered = false

    var body: some View {
        let otherFolders = item.collections.filter { library.folders[$0] != nil && $0 != folderKey }
        let hasMeta = !item.firstAuthor.isEmpty || !item.yearText.isEmpty || !otherFolders.isEmpty
        HStack(alignment: .center, spacing: PaperStyle.s4) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(theme.paperTitleFont)
                    .foregroundStyle(theme.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(item.title)
                if hasMeta {
                    HStack(spacing: 8) {
                        if !item.firstAuthor.isEmpty {
                            Text(item.firstAuthor)
                                .font(theme.captionFont)
                                .foregroundStyle(theme.secondaryInk)
                                .lineLimit(1)
                        }
                        if !item.yearText.isEmpty {
                            Text(item.yearText)
                                .font(theme.monoCaptionFont)
                                .foregroundStyle(theme.secondaryInk)
                        }
                        FolderChips(keys: otherFolders, library: library)
                    }
                }
            }
            Spacer(minLength: PaperStyle.s2)
            HStack(spacing: 10) {
                if item.hasPDF {
                    HStack(spacing: 3) {
                        Image(systemName: "paperclip").font(.system(size: 10, weight: .semibold))
                        Text("PDF").font(theme.monoCaptionFont)
                    }
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(theme.wash, in: RoundedRectangle(cornerRadius: theme.smallRadius))
                    .help("有 PDF")
                }
                Text(item.addedDay)
                    .font(theme.monoCaptionFont)
                    .foregroundStyle(theme.faintInk)
                    .frame(width: 78, alignment: .trailing)
            }
        }
        .padding(.horizontal, PaperStyle.s6).padding(.vertical, 10)
        .background(selected ? theme.wash : (hovered ? theme.hoverWash : .clear))
        .overlay(alignment: .leading) {
            if selected { Rectangle().fill(theme.accent).frame(width: 3) }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.subtleLine).frame(height: theme.borderWidth).padding(.horizontal, PaperStyle.s6)
        }
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .onTapGesture(perform: onTap)
    }
}

private struct FolderChips: View {
    @Environment(\.paperTheme) private var theme
    let keys: [String], library: Library
    var body: some View {
        if !keys.isEmpty {
            HStack(spacing: PaperStyle.s2) {
                ForEach(keys.prefix(3), id: \.self) { key in
                    if let folder = library.folders[key] {
                        HStack(spacing: PaperStyle.s1) { BranchDot(path: folder.path); Text(Naming.leaf(folder.name)).lineLimit(1) }
                    }
                }
                if keys.count > 3 { Text("+\(keys.count - 3)").foregroundStyle(theme.faintInk) }
            }
            .font(theme.captionFont).foregroundStyle(theme.secondaryInk)
            .help(keys.compactMap { library.folders[$0].map { Naming.trail($0.path) } }.joined(separator: "\n"))
        }
    }
}
