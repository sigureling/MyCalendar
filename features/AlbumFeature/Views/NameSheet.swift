import SwiftUI
import AppKit

struct NameRequest: Identifiable {
    let shelf: AlbumShelf
    let id = UUID()
}

struct NameSheet: View {
    let request: NameRequest
    let existing: Set<String>
    let commit: (String) -> Void
    let close: () -> Void
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("新建\(request.shelf.noun)")
                .font(.system(size: 18, weight: .semibold, design: .serif))
                .foregroundStyle(AlbumTheme.ink)
            TextField("名称", text: $name)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .foregroundStyle(AlbumTheme.ink)
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(AlbumTheme.canvas, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(AlbumTheme.hairline, lineWidth: 1))
                .focused($focused)
                .onSubmit { if canSubmit { done() } }
            if !valid, !name.isEmpty {
                Text("名称不能以点开头或含 / :").font(AlbumTheme.font).foregroundStyle(AlbumTheme.accent)
            } else if duplicate {
                Text("已存在同名\(request.shelf.noun)").font(AlbumTheme.font).foregroundStyle(AlbumTheme.accent)
            }
            HStack {
                Spacer()
                Button("取消", action: close).keyboardShortcut(.cancelAction)
                Button("确定", action: done).keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).disabled(!canSubmit)
            }
        }
        .padding(22)
        .frame(width: 380)
        .background(AlbumTheme.surface)
        .tint(AlbumTheme.accent)
        .preferredColorScheme(.dark)
        .onAppear {
            name = "新\(request.shelf.noun)"
            focused = true
            Task { @MainActor in
                NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
            }
        }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool { AlbumNaming.valid(name) }
    private var duplicate: Bool { existing.contains(trimmed.lowercased()) }
    private var canSubmit: Bool { valid && !duplicate }

    private func done() { commit(name); close() }
}
