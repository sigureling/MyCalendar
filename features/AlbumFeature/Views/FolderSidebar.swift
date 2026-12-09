import SwiftUI

struct FolderSidebar: View {
    let model: AlbumModel
    let ask: (NameRequest) -> Void
    @State private var dropTarget: URL?

    var body: some View {
        VStack(spacing: 0) {
            masthead
            List(selection: Binding(get: { model.folder }, set: { if let url = $0 { model.open(url) } })) {
                ForEach(Array(AlbumShelf.allCases.enumerated()), id: \.element) { idx, shelf in
                    Section {
                        ForEach(model.library[shelf]) { folder in
                            row(folder, symbol: shelf == .series ? "photo.stack" : "film")
                        }
                    } header: {
                        HStack(spacing: 6) {
                            heading(index: String(format: "%02d", idx + 1), title: shelf.title)
                            Spacer()
                            SidebarAddButton(label: "新建\(shelf.noun)") { ask(NameRequest(shelf: shelf)) }
                        }
                    }
                }
                Section {
                    OutlineGroup(model.library.folders, children: \.children) { folder in
                        row(folder, symbol: "folder")
                    }
                } header: {
                    heading(index: "03", title: "数据库")
                }
            }
            .listStyle(.sidebar).scrollContentBackground(.hidden)
        }
        .background {
            FilmBackdrop(sidebar: true)
        }
        .overlay(alignment: .trailing) {
            Rectangle().fill(AlbumTheme.hairline).frame(width: 0.5).ignoresSafeArea()
        }
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Circle()
                    .fill(AlbumTheme.accent)
                    .frame(width: 6, height: 6)
                    .shadow(color: AlbumTheme.accent.opacity(0.85), radius: 5)
                Text("DARKROOM")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .tracking(2.6)
                    .foregroundStyle(AlbumTheme.ink)
                Spacer(minLength: 0)
                Text("暗房")
                    .font(.system(size: 11, weight: .regular, design: .serif))
                    .foregroundStyle(AlbumTheme.brass.opacity(0.85))
            }
            Rectangle()
                .fill(LinearGradient(colors: [AlbumTheme.brass.opacity(0.45), AlbumTheme.hairline, .clear],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 0.75)
        }
        .padding(.horizontal, 16)
        .padding(.top, 38)
        .padding(.bottom, 10)
    }

    private func heading(index: String, title: String) -> some View {
        HStack(spacing: 6) {
            Text(index)
                .font(AlbumTheme.eyebrow)
                .foregroundStyle(AlbumTheme.brass.opacity(0.75))
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(AlbumTheme.muted)
        }
        .textCase(nil)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }

    private func row(_ folder: AlbumFolder, symbol: String) -> some View {
        let isDrop = dropTarget == folder.url
        let active = model.folder == folder.url
        return HStack(spacing: 9) {
            Image(systemName: symbol)
                .font(AlbumTheme.rowIcon)
                .foregroundStyle(active ? AlbumTheme.accent : AlbumTheme.brass.opacity(0.72))
                .frame(width: 16)
            Text(folder.name)
                .font(AlbumTheme.row.weight(active ? .medium : .regular))
                .foregroundStyle(active ? AlbumTheme.ink : AlbumTheme.ink.opacity(0.82))
                .lineLimit(1)
            Spacer(minLength: 0)
            if active {
                Circle().fill(AlbumTheme.accent).frame(width: 4, height: 4)
            }
        }
        .padding(.vertical, 4)
        .tag(folder.url)
        .listRowBackground(isDrop ? dropHighlight : nil)
        .dropDestination(for: String.self) { tokens, _ in
            drop(tokens, to: folder.url)
        } isTargeted: { dropTarget = $0 ? folder.url : (dropTarget == folder.url ? nil : dropTarget) }
    }

    private var dropHighlight: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(AlbumTheme.accent.opacity(0.24))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(AlbumTheme.accent, lineWidth: 1.2))
            .padding(.horizontal, 4)
    }

    private func drop(_ tokens: [String], to folder: URL) -> Bool {
        let urls = tokens.compactMap(AlbumDrag.url)
        guard let first = urls.first else { return false }
        let items = urls.count == 1 ? model.targets(for: first) : urls
        if AlbumLibrary.shelf(of: folder, root: model.root) != nil { model.copy(items, to: folder) } else { model.move(items, to: folder) }
        return true
    }
}

private struct SidebarAddButton: View {
    let label: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(hovered ? AlbumTheme.ink : AlbumTheme.muted)
                .frame(width: 18, height: 18)
                .background(hovered ? AlbumTheme.elevated : Color.clear, in: Circle())
                .overlay(Circle().strokeBorder(hovered ? AlbumTheme.border : Color.clear, lineWidth: 0.6))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
        .help(label)
    }
}
