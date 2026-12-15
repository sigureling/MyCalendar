import SwiftUI

public struct ReaderStyle: Equatable {
    public let ink: Color
    public let accent: Color
    public let paper: NSColor
    public let wall: Color
    public let isDark: Bool
    public let brutal: Bool

    public init(ink: Color, accent: Color, paper: NSColor, wall: Color, isDark: Bool, brutal: Bool = false) {
        self.ink = ink; self.accent = accent; self.paper = paper; self.wall = wall; self.isDark = isDark; self.brutal = brutal
    }

    var fontDesign: Font.Design { brutal ? .monospaced : .serif }
    var hairline: Color { ink.opacity(isDark ? 0.20 : 0.12) }
    func surface(_ opacity: Double) -> Color { (isDark ? wall : Color(nsColor: paper)).opacity(opacity) }
}

public struct PDFReaderView: View {
    let reading: PDFReading
    let style: ReaderStyle
    let back: String
    let showTitle: Bool
    @State private var showingTOC = false
    @State private var hovering = false
    @State private var footer = false
    @State private var scrubbing = false

    public init(reading: PDFReading, style: ReaderStyle, back: String, showTitle: Bool = true) {
        self.reading = reading; self.style = style; self.back = back; self.showTitle = showTitle
    }

    public var body: some View {
        let chrome = hovering || showingTOC
        let showFooter = footer || scrubbing
        GeometryReader { geo in
            HostedView(view: reading.host)
                .overlay(alignment: .top) { topBar.reveal(chrome, from: -6) }
                .overlay(alignment: .bottom) { statusLine.reveal(showFooter, from: 6) }
                .onContinuousHover { phase in
                    guard case .active(let point) = phase else {
                        if hovering || footer { hovering = false; footer = false }
                        return
                    }
                    let nextHovering = point.y < 64
                    let nextFooter = point.y > geo.size.height - 64
                    if nextHovering != hovering { hovering = nextHovering }
                    if nextFooter != footer { footer = nextFooter }
                }
        }
        .ignoresSafeArea().onChange(of: chrome) { reading.host.showChrome(chrome) }
        .onAppear { reading.start() }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            pill(back, icon: "chevron.left", iconSize: 11) { reading.onClose() }
                .help("返回（Esc）")
            if showTitle {
                Text(reading.title)
                    .font(.system(size: AppTypography.body, weight: .medium, design: style.fontDesign))
                    .lineLimit(1)
            }
            Spacer()
            pill("目录", icon: "list.bullet", iconSize: 11.5) { showingTOC.toggle() }
                .help("目录")
                .disabled(reading.toc.isEmpty)
                .opacity(reading.toc.isEmpty ? 0.45 : 1)
                .popover(isPresented: $showingTOC, arrowEdge: .bottom) {
                    TOCList(entries: reading.toc, current: reading.page, style: style) { entry in
                        showingTOC = false
                        reading.stage.go(to: entry.chapter)
                    }
                }
        }
        .foregroundStyle(style.ink)
        .padding(.leading, reading.fullScreen ? 20 : 84).padding(.trailing, 20).padding(.top, 8).frame(height: 44)
    }

    private func pill(_ title: String, icon: String, iconSize: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: iconSize, weight: .medium))
                Text(title).font(.system(size: AppTypography.label, weight: .medium, design: style.fontDesign))
            }
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background(style.surface(0.72), in: Capsule())
            .overlay(Capsule().strokeBorder(style.hairline, lineWidth: 0.6))
        }
        .buttonStyle(.plain)
    }

    private var statusLine: some View {
        let progress = Double(reading.page + 1) / Double(max(reading.pages, 1))
        return VStack(spacing: 7) {
            HStack(spacing: 12) {
                Text(reading.chapterTitle ?? reading.title).lineLimit(1)
                Spacer()
                Text("第 \(reading.page + 1) / \(reading.pages) 页 · \(Int((progress * 100).rounded()))%")
                    .monospacedDigit()
            }
            GeometryReader { geo in
                let w = max(geo.size.width, 1)
                let knob: CGFloat = scrubbing ? 11 : 8
                ZStack(alignment: .leading) {
                    Capsule().fill(style.ink.opacity(0.18)).frame(height: scrubbing ? 5 : 3.5)
                    Capsule().fill(style.accent).frame(width: max(4, w * progress), height: scrubbing ? 5 : 3.5)
                    Circle().fill(style.accent)
                        .frame(width: knob, height: knob)
                        .offset(x: max(0, min(w - knob, w * progress - knob / 2)))
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        scrubbing = true
                        let ratio = min(max(drag.location.x / w, 0), 1)
                        reading.jump(toPage: Int((ratio * Double(max(reading.pages - 1, 0))).rounded()))
                    }
                    .onEnded { _ in scrubbing = false })
                .animation(.easeOut(duration: 0.14), value: scrubbing)
            }
            .frame(height: 14)
        }
        .font(.system(size: AppTypography.label, design: style.fontDesign))
        .foregroundStyle(style.ink)
        .padding(.horizontal, 18).padding(.vertical, 9)
        .background(style.surface(0.78), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(style.hairline, lineWidth: 0.6))
        .padding(.horizontal, 28).padding(.bottom, 12)
    }
}

private extension View {
    func reveal(_ shown: Bool, from dy: CGFloat) -> some View {
        opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : dy)
            .animation(.easeOut(duration: 0.22), value: shown)
            .allowsHitTesting(shown)
    }
}

private struct TOCList: View {
    let entries: [TOCEntry]
    let current: Int
    let style: ReaderStyle
    let select: (TOCEntry) -> Void
    @State private var hovered: Int?

    var body: some View {
        let active = entries.lastIndex { $0.chapter <= current }
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("目录").font(.system(size: AppTypography.body, weight: .medium, design: style.fontDesign)).foregroundStyle(style.ink)
                Spacer()
                Text("\(entries.count) 章").font(.system(size: AppTypography.caption, design: .monospaced)).foregroundStyle(style.ink)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(entries.indices, id: \.self) { index in
                            let entry = entries[index]
                            let isCurrent = index == active
                            Button { select(entry) } label: {
                                HStack(spacing: 8) {
                                    Circle().fill(isCurrent ? style.accent : .clear).frame(width: 5, height: 5)
                                    Text(entry.title)
                                        .font(.system(size: AppTypography.body, weight: isCurrent ? .medium : .regular, design: style.fontDesign))
                                        .foregroundStyle(isCurrent ? style.accent : style.ink)
                                        .lineLimit(2)
                                        .padding(.leading, CGFloat(min(entry.level, 3)) * 12)
                                    Spacer(minLength: 8)
                                    Text("\(entry.chapter + 1)")
                                        .font(.system(size: AppTypography.caption, design: .monospaced)).monospacedDigit()
                                        .foregroundStyle(isCurrent ? style.accent : style.ink)
                                }
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isCurrent ? style.accent.opacity(0.12) : (hovered == index ? style.ink.opacity(0.06) : .clear)))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .onHover { hovered = $0 ? index : (hovered == index ? nil : hovered) }
                            .id(index)
                        }
                    }
                    .padding(8)
                }
                .onAppear { if let active { proxy.scrollTo(active, anchor: .center) } }
            }
        }
        .frame(width: 310, height: 420)
        .background(style.wall)
    }
}
