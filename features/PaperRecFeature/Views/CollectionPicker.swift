import SwiftUI

enum PickRequest {
    case addItems([String])
    case importArxiv(id: String, title: String, suggested: [String] = [])
    case moveItems([String], from: String)
    case moveCollection(String)
    case merge(String)
}

struct CollectionPicker: View {
    @Environment(\.paperTheme) private var theme
    @ObservedObject var client: PaperRecClient
    let library: Library
    let profile: LibraryProfile
    let request: PickRequest
    let close: () -> Void
    @State private var chosen = Set<String>()
    @State private var recommendedFolders: [FolderMatch] = []
    @State private var hovered: String?
    private static let top = ""

    var body: some View {
        let heading = heading
        VStack(alignment: .leading, spacing: PaperStyle.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(heading.title).font(theme.sheetTitleFont).foregroundStyle(theme.ink)
                Text(heading.subtitle).font(theme.captionFont).foregroundStyle(theme.secondaryInk).lineLimit(2)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    if !recommendedFolders.isEmpty {
                        Text("推荐分类").font(theme.headingFont).foregroundStyle(theme.accent).padding(.horizontal, PaperStyle.s2).padding(.vertical, 4)
                        ForEach(recommendedFolders) { match in
                            row(match.folderID, depth: 0, hint: match.matchedTerms.joined(separator: " · "), hoverKey: "rec:" + match.folderID)
                        }
                        Rectangle().fill(theme.line).frame(height: theme.borderWidth).padding(.vertical, 4)
                    }
                    if policy.allowsTop { row(Self.top, depth: 0, hoverKey: Self.top) }
                    ForEach(library.treeOrder(), id: \.self) { key in row(key, depth: library.depth(key), hoverKey: key) }
                }
                .padding(PaperStyle.s1)
            }
            .panel(theme).frame(minHeight: 300)
            HStack {
                if client.busy != nil { ProgressView().controlSize(.small) }
                if let error = client.error, client.busy == nil { Text(error).font(theme.captionFont).foregroundStyle(.red).lineLimit(2) }
                Spacer()
                Button("取消", action: close).buttonStyle(PaperButtonStyle()).keyboardShortcut(.cancelAction)
                Button(verb) { commit() }.buttonStyle(PaperButtonStyle(prominent: true)).keyboardShortcut(.defaultAction).disabled(chosen.isEmpty || client.busy != nil)
            }
        }
        .padding(PaperStyle.s6).frame(width: 520, height: 560).background(theme.canvas).onAppear {
            client.error = nil
            recommendedFolders = computeRecommendedFolders()
            if case .importArxiv(_, _, let suggested) = request, chosen.isEmpty, let first = suggested.first {
                chosen.insert(first)
            }
        }
    }

    private func computeRecommendedFolders() -> [FolderMatch] {
        let title = switch request {
        case .importArxiv(_, let title, _): title
        case .addItems(let keys), .moveItems(let keys, _): keys.compactMap { key in library.items.first { $0.id == key }?.title }.joined(separator: " ")
        case .moveCollection, .merge: ""
        }
        return profile.suggestFolders(title: title, excluding: policy.excluded, limit: 3)
    }

    private func row(_ key: String, depth: Int, hint: String? = nil, hoverKey: String) -> some View {
        let disabled = policy.excluded.contains(key), picked = chosen.contains(key)
        let folder = library.folders[key]
        let corner = theme.smallRadius
        return Button {
            if policy.multiple { if picked { chosen.remove(key) } else { chosen.insert(key) } } else { chosen = [key] }
        } label: {
            HStack(spacing: PaperStyle.s2) {
                Image(systemName: picked ? "checkmark.circle.fill" : "circle").font(.system(size: 14)).foregroundStyle(picked ? theme.accent : theme.secondaryInk.opacity(0.6))
                if let folder {
                    BranchDot(path: folder.path)
                    Text(Naming.leaf(folder.name)).foregroundStyle(theme.ink).lineLimit(1)
                    if let hint, !hint.isEmpty {
                        Text(hint).font(theme.captionFont).foregroundStyle(theme.accent).lineLimit(1)
                    }
                    Spacer(minLength: PaperStyle.s2)
                    Count(value: folder.direct)
                } else {
                    Image(systemName: "square.stack.3d.up").foregroundStyle(theme.secondaryInk)
                    Text("顶层").foregroundStyle(theme.ink)
                    Spacer()
                }
            }
            .font(theme.bodyFont).padding(.leading, CGFloat(depth) * 16 + PaperStyle.s2).padding(.trailing, PaperStyle.s2).padding(.vertical, 5)
            .background(picked ? theme.wash : (hovered == hoverKey ? theme.hoverWash : .clear), in: RoundedRectangle(cornerRadius: corner)).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? hoverKey : (hovered == hoverKey ? nil : hovered) }
        .disabled(disabled).opacity(disabled ? 0.4 : 1)
    }

    private var policy: (multiple: Bool, allowsTop: Bool, excluded: Set<String>) {
        switch request {
        case .addItems, .importArxiv: (true, false, [])
        case .moveItems(_, let from): (true, false, [from])
        case .moveCollection(let key):
            (false, true, library.subtree(key).union([library.folders[key]?.parent ?? Self.top]))
        case .merge(let key): (false, false, library.subtree(key))
        }
    }

    private func name(_ key: String) -> String { key.isEmpty ? "顶层" : Naming.leaf(library.folders[key]?.name ?? "") }
    private var targets: [String] {
        library.treeOrder().filter(chosen.contains) + (chosen.contains(Self.top) ? [Self.top] : [])
    }
    private var chosenNames: String {
        let names = targets.map(name)
        return names.count > 2 ? "“\(names[0])”等 \(names.count) 个分类" : names.map { "“\($0)”" }.joined(separator: "、")
    }

    private var heading: (title: String, subtitle: String) {
        switch request {
        case .addItems(let keys): ("添加到分类", "\(keys.count) 篇文献会同时出现在所选的分类里")
        case .importArxiv(let id, let title, _): ("导入到分类", "\(title) · arXiv:\(id)")
        case .moveItems(let keys, let from): ("移到分类", "\(keys.count) 篇文献离开“\(name(from))”，放进所选的分类")
        case .moveCollection(let key): ("移动“\(name(key))”", "连同子分类和文献一起移到新的上级")
        case .merge(let key): ("合并“\(name(key))”", "“\(name(key))”的文献和子分类并入所选分类，之后它本身移入回收站")
        }
    }
    private var verb: String {
        guard !chosen.isEmpty else { return "确定" }
        return switch request {
        case .addItems(let keys): "添加 \(keys.count) 篇到\(chosenNames)"
        case .importArxiv: "导入到\(chosenNames)"
        case .moveItems(let keys, _): "移动 \(keys.count) 篇到\(chosenNames)"
        case .moveCollection: "移到\(chosenNames)"
        case .merge: "合并到\(chosenNames)"
        }
    }

    private func commit() {
        let (operation, body, label): (PaperOperation, JSONValue, String) = switch request {
        case .addItems(let keys): (.file_items, ["keys": .strings(keys), "add": .strings(targets)], "添加 \(keys.count) 篇")
        case .importArxiv(let id, _, _): (.import_arxiv, ["id": .string(id), "add": .strings(targets)], "导入 arXiv:\(id)")
        case .moveItems(let keys, let from): (.file_items, ["keys": .strings(keys), "add": .strings(targets), "remove": [.string(from)]], "移动 \(keys.count) 篇")
        case .moveCollection(let key): (.move_collections, ["keys": [.string(key)], "parent": .string(targets.first ?? "")], "移动“\(name(key))”")
        case .merge(let key): (.merge_collection, ["source": .string(key), "target": .string(targets.first ?? "")], "合并“\(name(key))”")
        }
        client.writeClosing(operation, body, label: label, close: close)
    }
}
