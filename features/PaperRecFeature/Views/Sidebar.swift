import SwiftUI
import AppKit

enum ResearchMode: Hashable, CaseIterable {
    case notes, papers

    var title: String { self == .notes ? "笔记" : "论文" }
    var icon: String { self == .notes ? "note.text" : "books.vertical" }
}

struct ModeSwitch: View {
    @Environment(\.paperTheme) private var theme
    @Binding var mode: ResearchMode
    @Namespace private var indicator
    @State private var hovered: ResearchMode?

    var body: some View {
        let outerRadius = theme.radius == 0 ? 0 : min(theme.radius + 2, 7)
        let innerRadius = theme.smallRadius
        HStack(spacing: 2) {
            ForEach(ResearchMode.allCases, id: \.self) { item in
                let active = mode == item
                Button {
                    withAnimation(.easeOut(duration: 0.18)) { mode = item }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.icon)
                            .font(.system(size: 11, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? theme.accent : (hovered == item ? theme.ink : theme.secondaryInk))
                        Text(item.title)
                            .font(theme.captionFont.weight(active ? .semibold : .medium))
                            .foregroundStyle(active ? theme.ink : (hovered == item ? theme.ink : theme.secondaryInk))
                    }
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .background {
                        if active {
                            RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                                .fill(theme.surface)
                                .overlay(RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                                    .strokeBorder(theme.isBrutal ? theme.ink : theme.line, lineWidth: theme.borderWidth))
                                .shadow(color: theme.isBrutal ? .clear : theme.shadow, radius: 2, y: 1)
                                .matchedGeometryEffect(id: "mode", in: indicator)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovered = $0 ? item : (hovered == item ? nil : hovered) }
            }
        }
        .padding(2.5)
        .background(theme.canvas.opacity(theme.isBrutal ? 0.55 : 0.72), in: RoundedRectangle(cornerRadius: outerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: outerRadius, style: .continuous).strokeBorder(theme.line, lineWidth: theme.borderWidth))
    }
}

struct Sidebar: View {
    @Environment(\.paperTheme) private var theme
    let library: Library
    @Binding var scope: Scope
    @Binding var expanded: Set<String>
    @Binding var open: Bool
    let send: (Command) -> Void
    @State private var dropTarget: String?

    var body: some View {
        Group {
            if open {
                expandedBody
            } else {
                collapsedRail
            }
        }
        .background(theme.shelf)
        .onAppear(perform: reveal)
        .onChange(of: scope) { _, _ in reveal() }
        .onChange(of: library.roots) { _, _ in reveal() }
    }

    private var collapsedRail: some View {
        VStack(spacing: 0) {
            PaperIconButton(symbol: "sidebar.left", help: "展开侧栏（⌘\\）", size: 28, action: toggleSidebar)
                .keyboardShortcut("\\", modifiers: .command)
                .padding(.top, 10)
            Spacer(minLength: 0)
            Rectangle().fill(theme.subtleLine).frame(height: theme.borderWidth).padding(.horizontal, 8)
            PaperIconButton(symbol: "square.and.arrow.down", help: "导入 PDF 到当前分类…", size: 28) {
                send(.importPDFs)
            }
            .disabled(!inFolder)
            .padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var expandedBody: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            sectionHeader("发现")
                            Spacer(minLength: 0)
                            PaperIconButton(symbol: "sidebar.left", help: "收起侧栏（⌘\\）", size: 22, action: toggleSidebar)
                                .keyboardShortcut("\\", modifiers: .command)
                        }
                        SidebarItemRow(icon: "sparkles", title: "今日推荐", selected: scope == .recommend) {
                            scope = .recommend
                        }
                        ForEach(OnlineSite.all) { site in
                            let target = Scope.online(site)
                            SidebarItemRow(icon: site.icon, title: site.id == "arxiv" ? "arXiv 原站" : site.name, selected: scope == target) {
                                scope = target
                            }
                        }
                    }

                    Rectangle().fill(theme.subtleLine).frame(height: theme.borderWidth).padding(.horizontal, 6)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            sectionHeader("分类")
                            Count(value: library.items.count)
                            Spacer(minLength: 0)
                            PaperIconButton(symbol: "plus", help: "新建顶层分类", size: 22) {
                                send(.newCollection(parent: nil))
                            }
                        }
                        if library.roots.isEmpty {
                            Text("还没有分类")
                                .font(theme.captionFont)
                                .foregroundStyle(theme.faintInk)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                        } else {
                            LazyVStack(alignment: .leading, spacing: 2) {
                                ForEach(library.rows(expanded: expanded), id: \.key) { row in
                                    if let folder = library.folders[row.key] {
                                        SidebarFolderRow(
                                            folder: folder,
                                            row: row,
                                            selected: scope == .folder(folder.id),
                                            isExpanded: expanded.contains(row.key),
                                            isDrop: dropTarget == folder.id,
                                            select: { scope = .folder(folder.id) },
                                            toggle: { toggle(row.key) },
                                            rename: { send(.rename(folder.id)) }
                                        )
                                        .dropDestination(for: String.self) { items, _ in
                                            let keys = items.flatMap { $0.split(separator: "\n").map(String.init) }.filter { !$0.isEmpty }
                                            guard !keys.isEmpty, scope != .folder(folder.id) else { return false }
                                            send(.dropItems(keys, to: folder.id))
                                            return true
                                        } isTargeted: { targeted in
                                            dropTarget = targeted ? folder.id : (dropTarget == folder.id ? nil : dropTarget)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 12)
            }

            VStack(spacing: 0) {
                Rectangle().fill(theme.subtleLine).frame(height: theme.borderWidth)
                Button { send(.importPDFs) } label: {
                    Label("导入 PDF", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PaperButtonStyle(compact: true))
                .disabled(!inFolder)
                .help("导入 PDF 到当前分类…")
                .padding(.horizontal, 10).padding(.vertical, 10)
            }
        }
    }

    private var inFolder: Bool { if case .folder = scope { true } else { false } }

    private func toggleSidebar() {
        withAnimation(.easeOut(duration: 0.16)) { open.toggle() }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(theme.headingFont)
            .tracking(theme.isBrutal ? 1.2 : 0.8)
            .foregroundStyle(theme.secondaryInk)
            .padding(.horizontal, 8).padding(.vertical, 4)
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

struct SidebarDivider: View {
    @Environment(\.paperTheme) private var theme
    @Binding var width: CGFloat
    let range: ClosedRange<CGFloat>
    @State private var hovered = false
    @State private var dragStart: CGFloat?

    var body: some View {
        let active = hovered || dragStart != nil
        ZStack {
            Rectangle()
                .fill(active ? theme.accent.opacity(0.6) : theme.line)
                .frame(width: active ? max(theme.borderWidth, 1.5) : theme.borderWidth)
        }
        .frame(width: 7)
        .contentShape(Rectangle())
        .onHover { inside in
            guard hovered != inside else { return }
            hovered = inside
            if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .onDisappear {
            if hovered {
                hovered = false
                NSCursor.pop()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if dragStart == nil { dragStart = width }
                    let proposed = (dragStart ?? width) + value.translation.width
                    width = min(max(proposed, range.lowerBound), range.upperBound)
                }
                .onEnded { _ in dragStart = nil }
        )
        .padding(.horizontal, -3)
        .zIndex(2)
    }
}

private struct SidebarItemRow: View {
    @Environment(\.paperTheme) private var theme
    let icon: String
    let title: String
    let selected: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? theme.accent : theme.secondaryInk)
                    .frame(width: 16)
                Text(title)
                    .font(theme.bodyFont.weight(selected ? .semibold : .regular))
                    .foregroundStyle(selected ? theme.ink : theme.ink.opacity(0.86))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .sidebarRowChrome(theme: theme, selected: selected, hovered: hovered, drop: false)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

private struct SidebarFolderRow: View {
    @Environment(\.paperTheme) private var theme
    let folder: LibraryFolder
    let row: Library.Row
    let selected: Bool
    let isExpanded: Bool
    let isDrop: Bool
    let select: () -> Void
    let toggle: () -> Void
    let rename: () -> Void
    @State private var hovered = false

    var body: some View {
        HStack(spacing: 5) {
            if row.depth > 0 {
                HStack(spacing: 13) {
                    ForEach(0..<row.depth, id: \.self) { _ in
                        Rectangle().fill(theme.subtleLine).frame(width: 1)
                    }
                }
                .frame(height: 22)
                .padding(.leading, 7)
            }
            Button(action: toggle) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(theme.secondaryInk)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 16, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(row.hasChildren ? 1 : 0)
            .disabled(!row.hasChildren)
            BranchDot(path: folder.path)
            Text(Naming.leaf(folder.name))
                .font(theme.bodyFont.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? theme.ink : theme.ink.opacity(0.86))
                .lineLimit(1).truncationMode(.middle)
            Spacer(minLength: PaperStyle.s1)
            Count(value: folder.total)
                .help(folder.total == folder.direct ? "\(folder.direct) 篇" : "直接放在这里 \(folder.direct) 篇，含子分类共 \(folder.total) 篇")
        }
        .padding(.leading, 4).padding(.trailing, 8).padding(.vertical, 3)
        .sidebarRowChrome(theme: theme, selected: selected, hovered: hovered, drop: isDrop)
        .onHover { hovered = $0 }
        .onTapGesture {
            select()
            if NSApp.currentEvent?.clickCount == 2 { rename() }
        }
        .help(Naming.trail(folder.path))
    }
}

private extension View {
    func sidebarRowChrome(theme: PaperTheme, selected: Bool, hovered: Bool, drop: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.smallRadius, style: .continuous)
        return background(drop ? theme.wash : (selected ? theme.surface : (hovered ? theme.hoverWash : .clear)), in: shape)
            .overlay(alignment: .leading) {
                if selected && !drop {
                    Rectangle().fill(theme.accent).frame(width: 2.5).padding(.vertical, 4)
                }
            }
            .overlay {
                if drop {
                    shape.strokeBorder(theme.accent, lineWidth: theme.borderWidth)
                } else if selected {
                    shape.strokeBorder(theme.line, lineWidth: theme.borderWidth)
                }
            }
            .contentShape(shape)
    }
}
