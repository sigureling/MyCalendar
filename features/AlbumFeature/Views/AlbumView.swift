import SwiftUI
import QuickLook

enum GalleryMode: Int, CaseIterable, Identifiable {
    case contact = 0
    case editorial = 1
    case gallery = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .contact: "印样"
        case .editorial: "画册"
        case .gallery: "展墙"
        }
    }

    var icon: String {
        switch self {
        case .contact: "square.grid.3x3"
        case .editorial: "rectangle.grid.2x2"
        case .gallery: "rectangle.portrait"
        }
    }

    var rowHeight: CGFloat {
        switch self {
        case .contact: 145
        case .editorial: 225
        case .gallery: 345
        }
    }

    var gap: CGFloat {
        switch self {
        case .contact: 6
        case .editorial: 10
        case .gallery: 16
        }
    }
}

struct AlbumView: View {
    @Bindable var model: AlbumModel
    @State private var thumbnails = Thumbnails()
    @State private var preview: URL?
    @State private var naming: NameRequest?
    @State private var mode: GalleryMode = .editorial

    var body: some View {
        NavigationSplitView {
            FolderSidebar(model: model, ask: { naming = $0 })
                .navigationSplitViewColumnWidth(min: 196, ideal: 230, max: 320)
        } detail: {
            VStack(spacing: 0) {
                topBar
                if let error = model.error {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(AlbumTheme.accent)
                        Text(error).font(AlbumTheme.font).foregroundStyle(AlbumTheme.ink).lineLimit(2)
                        Spacer()
                        Button { model.error = nil } label: {
                            Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).foregroundStyle(AlbumTheme.faint)
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.horizontal, 28).padding(.vertical, 8)
                    .background(AlbumTheme.safelight.opacity(0.32))
                    .overlay(alignment: .bottom) { Rectangle().fill(AlbumTheme.accent.opacity(0.4)).frame(height: 0.5) }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                if model.visible.isEmpty {
                    emptyState
                } else {
                    PhotoGrid(model: model, mode: mode, summary: summary, eyebrow: shelfEyebrow, thumbnails: thumbnails) { preview = $0 }
                }
            }
            .background {
                FilmBackdrop()
            }
            .animation(.easeOut(duration: 0.18), value: model.error)
        }
        .toolbar(removing: .sidebarToggle).ignoresSafeArea().tint(AlbumTheme.accent)
        .preferredColorScheme(.dark)
        .quickLookPreview($preview, in: model.visible.map(\.url))
        .sheet(item: $naming) { request in
            let existing = Set(model.library[request.shelf].map { $0.name.lowercased() })
            NameSheet(request: request, existing: existing, commit: { model.create($0, on: request.shelf) }, close: { naming = nil })
        }
    }

    private var shelfEyebrow: String {
        switch model.shelf {
        case .series?: "SERIES · 摄影集"
        case .videos?: "MOTION · 视频项目"
        case nil: "ARCHIVE · 暗房图库"
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(model.title)
                    .font(AlbumTheme.title)
                    .foregroundStyle(AlbumTheme.ink)
                    .lineLimit(1)
                Text(shelfEyebrow)
                    .font(AlbumTheme.eyebrow)
                    .tracking(1.6)
                    .foregroundStyle(AlbumTheme.brass.opacity(0.75))
                    .lineLimit(1)
            }
            Spacer(minLength: 10)
            if let busy = model.busy {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text(busy).font(AlbumTheme.font).foregroundStyle(AlbumTheme.muted)
                }
                .transition(.opacity)
            }
            if let last = model.history.last {
                UndoChip(label: last.label.isEmpty ? "撤销" : "撤销\(last.label)") { model.undo() }
            }
            filterBar
            modeBar
        }
        .padding(.horizontal, 36).padding(.top, 20).padding(.bottom, 12)
        .background(AlbumTheme.canvas.opacity(0.68))
        .overlay(alignment: .bottom) {
            Rectangle().fill(AlbumTheme.hairline).frame(height: 0.5)
        }
        .animation(.easeOut(duration: 0.16), value: model.history.count)
    }

    private var filterBar: some View {
        HStack(spacing: 2) {
            ForEach(AlbumFilter.allCases, id: \.self) { item in
                let active = model.filter == item
                Button { model.filter = item } label: {
                    Text(item.rawValue)
                        .font(.system(size: 11.5, weight: active ? .medium : .regular))
                        .foregroundStyle(active ? AlbumTheme.ink : AlbumTheme.muted)
                        .padding(.horizontal, 10).padding(.vertical, 4.5)
                        .background(active ? AlbumTheme.elevated : Color.clear, in: Capsule())
                        .overlay(Capsule().strokeBorder(active ? AlbumTheme.border : Color.clear, lineWidth: 0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(AlbumTheme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(AlbumTheme.hairline, lineWidth: 0.7))
        .animation(.easeOut(duration: 0.15), value: model.filter)
    }

    private var modeBar: some View {
        HStack(spacing: 2) {
            ForEach(GalleryMode.allCases) { item in
                let active = mode == item
                Button { withAnimation(.easeOut(duration: 0.2)) { mode = item } } label: {
                    HStack(spacing: 4) {
                        Image(systemName: item.icon).font(.system(size: 10, weight: .medium))
                        Text(item.title).font(.system(size: 11, weight: active ? .medium : .regular))
                    }
                    .foregroundStyle(active ? AlbumTheme.ink : AlbumTheme.muted)
                    .padding(.horizontal, 9).padding(.vertical, 4.5)
                    .background(active ? AlbumTheme.elevated : Color.clear, in: Capsule())
                    .overlay(Capsule().strokeBorder(active ? AlbumTheme.brass.opacity(0.45) : Color.clear, lineWidth: 0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(AlbumTheme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(AlbumTheme.hairline, lineWidth: 0.7))
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(AlbumTheme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(AlbumTheme.brass.opacity(0.32), lineWidth: 0.8))
                    .frame(width: 96, height: 74)
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .strokeBorder(AlbumTheme.hairline, lineWidth: 0.6)
                    .frame(width: 80, height: 58)
                Image(systemName: model.shelf == .videos ? "film.stack" : "camera.aperture")
                    .font(.system(size: 26, weight: .ultraLight))
                    .foregroundStyle(AlbumTheme.brass.opacity(0.85))
            }
            VStack(spacing: 5) {
                Text(emptyTitle)
                    .font(.system(size: 20, weight: .light, design: .serif))
                    .foregroundStyle(AlbumTheme.ink)
                Text(shelfEyebrow)
                    .font(AlbumTheme.eyebrow)
                    .tracking(2)
                    .foregroundStyle(AlbumTheme.faint)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyTitle: String {
        if model.filter != .all, !model.entries.isEmpty { return "这里没有\(model.filter.rawValue)" }
        return model.shelf.map { "这个\($0.noun)还是空的" } ?? "这里没有照片或视频"
    }

    private var summary: String {
        let items = model.visible
        let photos = items.filter(\.isImage)
        let videos = items.filter(\.isVideo)
        let totalDuration = videos.compactMap(\.duration).reduce(0, +)
        var parts: [String] = []
        switch model.filter {
        case .photos:
            parts.append("\(photos.count) 张照片")
            if let span = AlbumText.span(photos.map(\.shot)) { parts.append(span) }
        case .videos:
            parts.append("\(videos.count) 段视频")
            if totalDuration > 0 { parts.append("总时长 " + AlbumText.clock(totalDuration)) }
        case .all:
            if !photos.isEmpty { parts.append("\(photos.count) 张照片") }
            if !videos.isEmpty {
                parts.append("\(videos.count) 段视频")
                if totalDuration > 0 { parts.append("总时长 " + AlbumText.clock(totalDuration)) }
            }
            if parts.isEmpty { parts.append("\(items.count) 项") }
            if let span = AlbumText.span(items.filter(\.isMedia).map(\.shot)) { parts.append(span) }
        }
        return parts.joined(separator: " · ")
    }
}

private struct UndoChip: View {
    let label: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "arrow.uturn.backward").font(.system(size: 10, weight: .semibold))
                Text(label).font(.system(size: 11, weight: .medium)).lineLimit(1)
            }
            .foregroundStyle(hovered ? AlbumTheme.ink : AlbumTheme.brass)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(hovered ? AlbumTheme.elevated : AlbumTheme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(AlbumTheme.brass.opacity(hovered ? 0.55 : 0.28), lineWidth: 0.7))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
    }
}
