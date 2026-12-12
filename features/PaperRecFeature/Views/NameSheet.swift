import SwiftUI

enum NameRequest {
    case create(parent: String?)
    case rename(String)
}

struct NameSheet: View {
    @Environment(\.paperTheme) private var theme
    @ObservedObject var client: PaperRecClient
    let library: Library
    let request: NameRequest
    let close: () -> Void
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: PaperStyle.s4) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(theme.sheetTitleFont).foregroundStyle(theme.ink)
                Text(place).font(theme.captionFont).foregroundStyle(theme.secondaryInk).lineLimit(1).truncationMode(.head)
            }
            TextField("分类名称", text: $name)
                .textFieldStyle(.plain)
                .font(theme.bodyFont)
                .foregroundStyle(theme.ink)
                .focused($focused)
                .onSubmit { if problem == nil { commit() } }
                .padding(.horizontal, PaperStyle.s2).padding(.vertical, 7)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: theme.radius))
                .overlay(RoundedRectangle(cornerRadius: theme.radius).stroke(focused ? theme.accent : theme.line, lineWidth: theme.borderWidth))
            Text(problem ?? client.error ?? " ").font(theme.captionFont).foregroundStyle(problem == nil && client.error == nil ? .clear : .red)
            HStack {
                if client.busy != nil { ProgressView().controlSize(.small) }
                Spacer()
                Button("取消", action: close).buttonStyle(PaperButtonStyle()).keyboardShortcut(.cancelAction)
                Button(verb) { commit() }.buttonStyle(PaperButtonStyle(prominent: true)).keyboardShortcut(.defaultAction)
                    .disabled(problem != nil || client.busy != nil || trimmed == original)
            }
        }
        .padding(PaperStyle.s6).frame(width: 420).background(theme.canvas).onAppear { name = original; client.error = nil; focused = true }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var original: String { if case .rename(let key) = request { library.folders[key]?.name ?? "" } else { "" } }
    private var parent: String? {
        switch request {
        case .create(let parent): parent
        case .rename(let key): library.folders[key]?.parent
        }
    }
    private var title: String { if case .rename = request { "重命名分类" } else { "新建分类" } }
    private var verb: String { if case .rename = request { "重命名" } else { "新建" } }
    private var place: String { parent.flatMap { library.folders[$0] }.map { "放在“\(Naming.trail($0.path))”下" } ?? "放在顶层" }

    private var problem: String? {
        if trimmed.isEmpty { return name.isEmpty ? nil : "名称不能只有空格" }
        if trimmed.contains("/") { return "名称里不能有“/”" }
        let siblings = parent.flatMap { library.folders[$0]?.children } ?? library.roots
        if trimmed != original, siblings.contains(where: { library.folders[$0]?.name == trimmed }) { return "这一层已经有“\(trimmed)”" }
        return nil
    }

    private func commit() {
        guard !trimmed.isEmpty, problem == nil else { return }
        let (operation, body, label): (PaperOperation, JSONValue, String) = switch request {
        case .create(let parent): (.create_collection, ["parent": .string(parent ?? ""), "name": .string(trimmed)], "新建“\(trimmed)”")
        case .rename(let key): (.rename_collection, ["key": .string(key), "name": .string(trimmed)], "重命名为“\(trimmed)”")
        }
        client.writeClosing(operation, body, label: label, close: close)
    }
}
