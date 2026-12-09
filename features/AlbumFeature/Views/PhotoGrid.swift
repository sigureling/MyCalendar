import SwiftUI
import AppKit

@MainActor
private final class FrameStore {
    var frames: [URL: CGRect] = [:]
}

struct PhotoGrid: View {
    let model: AlbumModel
    let mode: GalleryMode
    let summary: String
    let eyebrow: String
    let thumbnails: Thumbnails
    let preview: (URL) -> Void
    @State private var anchor: URL?
    @State private var frameStore = FrameStore()
    @State private var marquee: CGRect?
    @State private var kept: Set<URL> = []
    @FocusState private var gridFocused: Bool
    private let margin: CGFloat = 36

    private var gap: CGFloat { mode.gap }
    private var rowHeight: CGFloat { mode.rowHeight }

    private var previewTarget: URL? {
        anchor ?? model.visible.first { model.selection.contains($0.url) }?.url
    }

    private var currentIndex: Int? {
        let items = model.visible
        return anchor.flatMap { url in items.firstIndex { $0.url == url } } ?? items.firstIndex { model.selection.contains($0.url) }
    }

    var body: some View {
        GeometryReader { proxy in
            let items = model.visible
            let contentWidth = max(1, proxy.size.width - margin * 2)
            ScrollViewReader { scrollProxy in
                ZStack(alignment: .bottom) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            GalleryHero(
                                title: model.title,
                                eyebrow: eyebrow,
                                summary: summary,
                                items: items,
                                thumbnails: thumbnails,
                                width: contentWidth,
                                onOpen: preview
                            )
                            .padding(.horizontal, margin)
                            .padding(.top, 22)
                            .padding(.bottom, 18)
                            LazyVStack(alignment: .leading, spacing: gap) {
                                ForEach(model.groupedDays) { day in
                                    Section {
                                        rows(day, width: contentWidth)
                                    } header: {
                                        DayDivider(day: day.day, count: day.items.count)
                                            .padding(.top, 22)
                                            .padding(.bottom, 8)
                                    }
                                }
                            }
                            .padding(.horizontal, margin)
                            GalleryColophon(count: items.count)
                                .padding(.horizontal, margin)
                                .padding(.top, 36)
                                .padding(.bottom, model.selection.isEmpty ? 36 : 86)
                        }
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .topLeading)
                        .background {
                            Color.clear.contentShape(Rectangle()).onTapGesture {
                                clearSelection()
                                gridFocused = true
                            }
                            .gesture(sweep)
                        }
                        .overlay(alignment: .topLeading) {
                            if let marquee {
                                let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
                                shape.fill(AlbumTheme.brass.opacity(0.14))
                                    .overlay(shape.stroke(AlbumTheme.brass.opacity(0.85), lineWidth: 1))
                                    .frame(width: marquee.width, height: marquee.height)
                                    .offset(x: marquee.minX, y: marquee.minY)
                                    .allowsHitTesting(false)
                            }
                        }
                        .coordinateSpace(name: "grid")
                    }
                    .focusable()
                    .focused($gridFocused)
                    .focusEffectDisabled()
                    .onAppear { gridFocused = true }
                    .onChange(of: model.folder) {
                        anchor = nil
                        frameStore.frames.removeAll()
                        gridFocused = true
                    }
                    .onKeyPress(.space) {
                        guard let target = previewTarget else { return .ignored }
                        preview(target)
                        return .handled
                    }
                    .onKeyPress(.escape) {
                        guard !model.selection.isEmpty else { return .ignored }
                        clearSelection()
                        return .handled
                    }
                    .onKeyPress(.leftArrow) { stepSelection(-1, scrollProxy: scrollProxy) }
                    .onKeyPress(.rightArrow) { stepSelection(1, scrollProxy: scrollProxy) }
                    .onKeyPress(.upArrow) { stepVertical(down: false, width: contentWidth, scrollProxy: scrollProxy) }
                    .onKeyPress(.downArrow) { stepVertical(down: true, width: contentWidth, scrollProxy: scrollProxy) }

                    if !model.selection.isEmpty {
                        SelectionDock(
                            selected: items.filter { model.selection.contains($0.url) },
                            onPreview: { previewTarget.map(preview) },
                            onClear: clearSelection
                        )
                        .padding(.bottom, 18)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.28, dampingFraction: 0.82), value: model.selection.isEmpty)
            }
        }
    }

    private func rows(_ day: ShotDay, width: CGFloat) -> some View {
        ForEach(JustifiedRows.layout(day.items.map(\.aspect), width: width, target: rowHeight, spacing: gap), id: \.items) { row in
            HStack(alignment: .top, spacing: gap) {
                ForEach(row.items, id: \.self) { index in
                    let entry = day.items[index]
                    cell(entry,
                         size: CGSize(width: row.height * JustifiedRows.clamp(entry.aspect), height: row.height),
                         plate: day.start + index + 1)
                }
            }
        }
    }

    private func clearSelection() {
        model.selection = []
        anchor = nil
    }

    private func stepSelection(_ delta: Int, scrollProxy: ScrollViewProxy) -> KeyPress.Result {
        let items = model.visible
        guard !items.isEmpty else { return .ignored }
        let nextIndex: Int
        if let currentIndex {
            nextIndex = min(max(0, currentIndex + delta), items.count - 1)
        } else {
            nextIndex = delta > 0 ? 0 : items.count - 1
        }
        focus(items[nextIndex].url, scrollProxy: scrollProxy)
        return .handled
    }

    private func stepVertical(down: Bool, width: CGFloat, scrollProxy: ScrollViewProxy) -> KeyPress.Result {
        let items = model.visible
        guard !items.isEmpty else { return .ignored }
        guard let currentIndex else {
            focus(down ? items[0].url : items[items.count - 1].url, scrollProxy: scrollProxy)
            return .handled
        }
        let currentURL = items[currentIndex].url
        if let cur = frameStore.frames[currentURL] {
            let candidates = frameStore.frames.compactMap { url, rect -> (URL, CGRect)? in
                if down { return rect.minY > cur.midY + 4 ? (url, rect) : nil }
                return rect.maxY < cur.midY - 4 ? (url, rect) : nil
            }
            if let nearestY = down ? candidates.map(\.1.minY).min() : candidates.map(\.1.maxY).max() {
                let rowItems = candidates.filter { abs((down ? $0.1.minY : $0.1.maxY) - nearestY) < 16 }
                if let best = rowItems.min(by: { abs($0.1.midX - cur.midX) < abs($1.1.midX - cur.midX) }) {
                    focus(best.0, scrollProxy: scrollProxy)
                    return .handled
                }
            }
        }
        let estimatedCols = max(1, Int((width / (rowHeight * 1.35 + gap)).rounded()))
        let nextIndex = min(max(0, currentIndex + (down ? estimatedCols : -estimatedCols)), items.count - 1)
        focus(items[nextIndex].url, scrollProxy: scrollProxy)
        return .handled
    }

    private func focus(_ target: URL, scrollProxy: ScrollViewProxy) {
        model.selection = [target]
        anchor = target
        withAnimation(.easeOut(duration: 0.14)) {
            scrollProxy.scrollTo(target)
        }
    }

    private var sweep: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named("grid")).onChanged { drag in
            gridFocused = true
            if marquee == nil { kept = NSEvent.modifierFlags.contains(.command) ? model.selection : [] }
            let box = CGRect(x: min(drag.startLocation.x, drag.location.x), y: min(drag.startLocation.y, drag.location.y),
                             width: abs(drag.location.x - drag.startLocation.x), height: abs(drag.location.y - drag.startLocation.y))
            marquee = box
            model.selection = kept.union(frameStore.frames.filter { $0.value.intersects(box) }.map(\.key))
        }
        .onEnded { _ in marquee = nil }
    }

    @ViewBuilder private func cell(_ entry: AlbumEntry, size: CGSize, plate: Int) -> some View {
        let base = PhotoCell(entry: entry, size: size, mode: mode, plate: plate,
                             selected: model.selection.contains(entry.url), thumbnails: thumbnails)
            .id(entry.url)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("grid")) } action: { frameStore.frames[entry.url] = $0 }
            .onDisappear { frameStore.frames[entry.url] = nil }
            .onTapGesture(count: 2) {
                gridFocused = true
                if !model.selection.contains(entry.url) { model.selection = [entry.url] }
                anchor = entry.url
                preview(entry.url)
            }
            .onTapGesture(count: 1) {
                gridFocused = true
                select(entry)
            }
        if entry.locked { base } else { base.draggable(AlbumDrag.token(entry.url)) }
    }

    private func select(_ entry: AlbumEntry) {
        if NSEvent.modifierFlags.contains(.shift), let anchor, let a = model.visible.firstIndex(where: { $0.url == anchor }),
           let b = model.visible.firstIndex(where: { $0.url == entry.url }) {
            model.selection = Set(model.visible[min(a, b)...max(a, b)].map(\.url))
        } else {
            if model.selection.remove(entry.url) == nil { model.selection.insert(entry.url) }
            anchor = entry.url
        }
    }
}

private struct GalleryHero: View {
    @Environment(\.displayScale) private var scale
    let title: String
    let eyebrow: String
    let summary: String
    let items: [AlbumEntry]
    let thumbnails: Thumbnails
    let width: CGFloat
    let onOpen: (URL) -> Void
    @State private var image: NSImage?
    @State private var hovered = false

    private let height: CGFloat = 228

    private var lead: AlbumEntry { items.first(where: \.isImage) ?? items[0] }

    private var cameras: [String] {
        var result: [String] = []
        for cam in items.lazy.compactMap(\.meta?.camera) where !result.contains(cam) {
            result.append(cam)
            if result.count == 3 { break }
        }
        return result
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        ZStack(alignment: .bottomLeading) {
            AlbumTheme.surface
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: width, height: height)
                    .scaleEffect(hovered ? 1.025 : 1.0)
                    .clipped()
                    .opacity(0.62)
                    .transition(.opacity)
            }
            LinearGradient(
                stops: [
                    .init(color: AlbumTheme.canvas.opacity(0.18), location: 0),
                    .init(color: AlbumTheme.canvas.opacity(0.52), location: 0.55),
                    .init(color: AlbumTheme.canvas.opacity(0.94), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            LinearGradient(
                colors: [AlbumTheme.canvas.opacity(0.75), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            LightLeak(opacity: 0.42)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text(eyebrow)
                        .font(AlbumTheme.eyebrow)
                        .tracking(2.2)
                        .foregroundStyle(AlbumTheme.brass)
                    Rectangle()
                        .fill(AlbumTheme.brass.opacity(0.45))
                        .frame(width: 28, height: 0.75)
                    Spacer(minLength: 0)
                    if !cameras.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(cameras, id: \.self) { cam in
                                Text(cam)
                                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(AlbumTheme.ink.opacity(0.85))
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(AlbumTheme.canvas.opacity(0.55), in: Capsule())
                                    .overlay(Capsule().strokeBorder(AlbumTheme.border, lineWidth: 0.6))
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(AlbumTheme.heroTitle)
                        .tracking(0.6)
                        .foregroundStyle(AlbumTheme.ink)
                        .shadow(color: .black.opacity(0.45), radius: 12, y: 2)
                        .lineLimit(1)
                    HStack(spacing: 10) {
                        Text(summary)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(AlbumTheme.muted)
                            .contentTransition(.numericText())
                        Spacer(minLength: 0)
                        if let specs = lead.meta?.specs, !specs.isEmpty {
                            Text(specs)
                                .font(AlbumTheme.mono)
                                .foregroundStyle(AlbumTheme.brass.opacity(0.85))
                        }
                    }
                }
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 22)
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(AlbumTheme.border.opacity(hovered ? 1 : 0.7), lineWidth: 0.75))
        .shadow(color: .black.opacity(0.45), radius: 18, y: 10)
        .onHover { hovered = $0 }
        .onTapGesture(count: 2) { onOpen(lead.url) }
        .animation(.easeOut(duration: 0.35), value: hovered)
        .task(id: "\(lead.url.path)|\(lead.date.timeIntervalSince1970)") {
            let loaded = await thumbnails.image(for: lead, side: max(width, 640), scale: scale)
            withAnimation(.easeOut(duration: 0.3)) { image = loaded }
        }
    }
}

private struct DayDivider: View {
    let day: Date
    let count: Int

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(AlbumText.day(day))
                .font(AlbumTheme.dayHeading)
                .tracking(0.5)
                .foregroundStyle(AlbumTheme.ink.opacity(0.92))
            Rectangle()
                .fill(LinearGradient(colors: [AlbumTheme.brass.opacity(0.35), AlbumTheme.hairline],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 0.75)
            Text(String(format: "%02d FRAMES", count))
                .font(AlbumTheme.eyebrow)
                .tracking(1.6)
                .foregroundStyle(AlbumTheme.faint)
                .monospacedDigit()
        }
    }
}

private struct GalleryColophon: View {
    let count: Int

    var body: some View {
        HStack(spacing: 14) {
            Rectangle()
                .fill(LinearGradient(colors: [.clear, AlbumTheme.hairline], startPoint: .leading, endPoint: .trailing))
                .frame(height: 0.5)
            Text(String(format: "FIN  ·  %02d FRAMES", count))
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .tracking(2.2)
                .foregroundStyle(AlbumTheme.faint.opacity(0.75))
                .fixedSize()
            Rectangle()
                .fill(LinearGradient(colors: [AlbumTheme.hairline, .clear], startPoint: .leading, endPoint: .trailing))
                .frame(height: 0.5)
        }
    }
}

private struct SelectionDock: View {
    let selected: [AlbumEntry]
    let onPreview: () -> Void
    let onClear: () -> Void
    @State private var previewHover = false
    @State private var clearHover = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        HStack(spacing: 12) {
            if selected.count == 1, let item = selected.first {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(item.name)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(AlbumTheme.ink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if let res = item.meta?.resolution {
                            Text(res)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(AlbumTheme.faint)
                        }
                    }
                    let line = [item.meta?.camera, item.meta?.specs, item.duration.map(AlbumText.clock)]
                        .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "  ·  ")
                    if !line.isEmpty {
                        Text(line)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(AlbumTheme.brass.opacity(0.92))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: 440, alignment: .leading)
            } else {
                HStack(spacing: 7) {
                    Circle().fill(AlbumTheme.accent).frame(width: 5, height: 5)
                    Text("已选 \(selected.count) 项")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AlbumTheme.ink)
                        .monospacedDigit()
                }
            }
            Rectangle().fill(AlbumTheme.hairline).frame(width: 0.5, height: 18)
            Button(action: onPreview) {
                HStack(spacing: 4.5) {
                    Image(systemName: "eye").font(.system(size: 10.5, weight: .medium))
                    Text("预览").font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(previewHover ? AlbumTheme.ink : AlbumTheme.ink.opacity(0.85))
                .padding(.horizontal, 9).padding(.vertical, 4.5)
                .background(previewHover ? AlbumTheme.elevated : AlbumTheme.surface.opacity(0.9),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(AlbumTheme.hairline, lineWidth: 0.6))
            }
            .buttonStyle(.plain)
            .onHover { previewHover = $0 }
            Button(action: onClear) {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(clearHover ? AlbumTheme.ink : AlbumTheme.muted)
                    .frame(width: 22, height: 22)
                    .background(clearHover ? AlbumTheme.elevated : Color.clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { clearHover = $0 }
            .help("取消选择")
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(shape.fill(AlbumTheme.shelf.opacity(0.92)))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(colors: [.clear, AlbumTheme.ink.opacity(0.14), .clear], startPoint: .leading, endPoint: .trailing))
                .frame(height: 0.5)
                .padding(.horizontal, 12)
        }
        .overlay(shape.strokeBorder(AlbumTheme.border.opacity(0.85), lineWidth: 0.6))
        .shadow(color: .black.opacity(0.48), radius: 18, y: 8)
        .animation(.easeOut(duration: 0.14), value: previewHover)
        .animation(.easeOut(duration: 0.14), value: clearHover)
    }
}

private struct PhotoCell: View {
    @Environment(\.displayScale) private var scale
    let entry: AlbumEntry
    let size: CGSize
    let mode: GalleryMode
    let plate: Int
    let selected: Bool
    let thumbnails: Thumbnails
    @State private var image: NSImage?
    @State private var hovered = false

    private var side: CGFloat { max(size.width, size.height) }

    private var badge: String? {
        let ext = entry.url.pathExtension.uppercased()
        return entry.isVideo || ext.isEmpty || ["JPG", "JPEG"].contains(ext) ? nil : ext
    }

    var body: some View {
        let radius: CGFloat = mode == .gallery ? 2 : 3
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        VStack(alignment: .leading, spacing: mode == .gallery ? 7 : 0) {
            ZStack {
                AlbumTheme.surface
                if let image {
                    Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
                        .frame(width: size.width, height: size.height)
                        .scaleEffect(hovered && !selected ? 1.018 : 1.0)
                        .clipped()
                        .transition(.opacity)
                } else if !entry.isMedia {
                    Image(systemName: "doc").font(.system(size: 22, weight: .light)).foregroundStyle(AlbumTheme.ink.opacity(0.3))
                }
            }
            .frame(width: size.width, height: size.height)
            .overlay(alignment: .bottom) {
                if hovered && mode != .gallery { captionOverlay }
            }
            .overlay(alignment: .bottomLeading) {
                if let duration = entry.duration, entry.isVideo, !hovered {
                    Label(AlbumText.clock(duration), systemImage: "play.fill")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit()).foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(.black.opacity(0.55), in: Capsule())
                        .padding(8)
                }
            }
            .overlay(alignment: .topTrailing) {
                if entry.locked {
                    Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(.white).shadow(radius: 2).padding(8)
                } else if let badge, hovered || mode == .contact {
                    Text(badge).font(.system(size: 8.5, weight: .semibold, design: .monospaced)).foregroundStyle(AlbumTheme.ink)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(AlbumTheme.canvas.opacity(0.72), in: RoundedRectangle(cornerRadius: 2.5, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 2.5, style: .continuous).strokeBorder(AlbumTheme.border, lineWidth: 0.5))
                        .padding(7)
                }
            }
            .overlay(alignment: .topLeading) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white, AlbumTheme.accent)
                        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                        .padding(8)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else if mode == .contact {
                    Text(String(format: "#%02d", plate))
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AlbumTheme.brass.opacity(0.92))
                        .padding(.horizontal, 5).padding(.vertical, 1.5)
                        .background(AlbumTheme.canvas.opacity(0.70), in: RoundedRectangle(cornerRadius: 2, style: .continuous))
                        .padding(6)
                }
            }
            .overlay {
                if selected {
                    shape.strokeBorder(AlbumTheme.accent, lineWidth: 2.5)
                } else {
                    shape.strokeBorder(hovered ? AlbumTheme.brass.opacity(0.55) : AlbumTheme.hairline, lineWidth: hovered ? 1 : 0.6)
                }
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(hovered ? 0.55 : 0.30), radius: hovered ? 14 : 6, y: hovered ? 6 : 3)

            if mode == .gallery {
                galleryPlate
            }
        }
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.24, dampingFraction: 0.78), value: selected)
        .animation(.easeOut(duration: 0.2), value: hovered)
        .task(id: "\(entry.url.path)|\(entry.date.timeIntervalSince1970)|\(Thumbnails.bucket(side))") {
            let loaded = await thumbnails.image(for: entry, side: side, scale: scale)
            withAnimation(.easeOut(duration: 0.22)) { image = loaded }
        }
    }

    private var captionOverlay: some View {
        VStack(alignment: .leading, spacing: 2.5) {
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(entry.name).font(.system(size: 11, weight: .medium)).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 4)
                Text(entry.isVideo ? entry.duration.map(AlbumText.clock) ?? "" : AlbumText.day(entry.shot))
                    .font(.system(size: 10, design: .monospaced)).monospacedDigit().opacity(0.8).fixedSize()
            }
            if let specs = entry.meta?.specs, !specs.isEmpty {
                HStack(spacing: 6) {
                    Text(specs)
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(AlbumTheme.brass)
                        .lineLimit(1)
                    if let cam = entry.meta?.camera {
                        Spacer(minLength: 4)
                        Text(cam)
                            .font(.system(size: 9, design: .monospaced))
                            .opacity(0.75)
                            .lineLimit(1)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10).padding(.top, 28).padding(.bottom, 8)
        .background(LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black.opacity(0.38), location: 0.45),
                .init(color: .black.opacity(0.76), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        ))
        .transition(.opacity)
    }

    private var galleryPlate: some View {
        VStack(alignment: .leading, spacing: 5) {
            Rectangle().fill(AlbumTheme.hairline).frame(height: 0.5)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(String(format: "PL.%02d", plate))
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AlbumTheme.brass.opacity(0.75))
                Text(entry.name)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(AlbumTheme.ink.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                if let specs = entry.meta?.specs, !specs.isEmpty {
                    Text(specs)
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(AlbumTheme.muted.opacity(0.9))
                        .lineLimit(1)
                } else if let duration = entry.duration, entry.isVideo {
                    Text(AlbumText.clock(duration))
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(AlbumTheme.muted.opacity(0.9))
                }
            }
        }
        .frame(width: size.width)
        .padding(.bottom, 4)
    }
}
