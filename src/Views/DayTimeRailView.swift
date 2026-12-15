import AppKit
import SwiftUI

private enum RailDragMode: Equatable {
    case move
    case resize(DayTimeRail.ResizeEdge)
}

private struct RailHoverKey: Equatable {
    let column, start, end: Int
    let blocked: Bool
}

private final class RailHover {
    var column = -1, y: CGFloat = 0
}

struct DayTimeRailView: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject var store: DataStore
    @EnvironmentObject var focus: FocusSession
    let dayKey: String
    let sunrise: Int?
    let sunset: Int?

    @State private var picking: (column: Int, y0: CGFloat, y1: CGFloat)?
    @State private var hover = RailHover()
    @State private var hoverKey: RailHoverKey?
    @State private var blockDrag: BlockDrag?

    private static let labelWidth: CGFloat = 40
    private static let columnGap: CGFloat = 12

    private struct BlockDrag: Equatable {
        let taskID: UUID
        let mode: RailDragMode
        let originalStart: Int
        let originalEnd: Int
        let grabOffset: CGFloat
        var previewStart: Int
        var previewEnd: Int
    }

    private static func minuteFloor(_ date: Date = .now) -> Date {
        Date(timeIntervalSinceReferenceDate: floor(date.timeIntervalSinceReferenceDate / 60) * 60)
    }

    var body: some View {
        GeometryReader { geo in
            Group {
                if dayKey == store.todayKey {
                    TimelineView(.periodic(from: Self.minuteFloor(), by: 60)) { context in
                        let now = Dates.key(context.date) == dayKey ? Dates.minute(context.date) : nil
                        railContent(now: now, geo: geo)
                    }
                } else {
                    railContent(now: nil, geo: geo)
                }
            }
            .padding(.horizontal, 8)
        }
        .tileStyle()
        .onDisappear { store.isDragging = false }
    }

    private func railContent(now: Int?, geo: GeometryProxy) -> some View {
        let innerWidth = max(1, geo.size.width - 16)
        let k = DayTimeRail.sunScale(columnWidth: (innerWidth - Self.columnGap) / 2,
                                     labelWidth: Self.labelWidth + 4, height: geo.size.height)
        let bands = [sunrise, sunset].compactMap { $0 }.map(DayTimeRail.sunBand)
        let tasks = effectiveTasks(store.data.tasks(on: dayKey))
        let blocks = RailPlan.blocks(tasks, avoiding: bands)
        return ZStack {
            HStack(spacing: Self.columnGap) {
                ForEach(0..<2, id: \.self) { column in
                    self.column(column, blocks: blocks.filter { $0.column == column }, now: now,
                                height: geo.size.height, railWidth: innerWidth, sunScale: k)
                }
            }
            Hairline(vertical: true).padding(.vertical, 10)
        }
        .coordinateSpace(name: "rail")
    }

    private func effectiveTasks(_ tasks: [TaskItem]) -> [TaskItem] {
        guard let drag = blockDrag else { return tasks }
        return tasks.map { task in
            guard task.id == drag.taskID else { return task }
            var copy = task
            copy.text = TimePrefix.retimed(task.text, start: drag.previewStart, end: drag.previewEnd)
            return copy
        }
    }

    private func column(_ column: Int, blocks: [RailPlan.Block], now: Int?, height: CGFloat, railWidth: CGFloat, sunScale k: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            skyBand(column, height: height)
            ForEach(0...12, id: \.self) { index in
                let isMajor = DayTimeRail.hour(column: column, index: index) % 360 == 0
                HStack(spacing: 4) {
                    Text(TimePrefix.clockText(DayTimeRail.hour(column: column, index: index)))
                        .font(.system(size: Theme.daySmallSize, weight: isMajor ? .medium : .regular,
                                      design: Theme.monoDesign)).monospacedDigit()
                        .foregroundStyle(isMajor ? theme.labelText : theme.secondaryText).frame(width: Self.labelWidth, alignment: .leading)
                        .opacity(DayTimeRail.hidesHourLabel(column: column, index: index, now: now, height: height) ? 0 : 1)
                    Rectangle().fill(isMajor ? theme.tickMajorHour : theme.tickHour).frame(height: 1)
                }
                .centered(at: DayTimeRail.y(offset: index * 60, height: height))
            }
            if let sunrise { sun(sunrise, rising: true, column: column, blocks: blocks, height: height, k: k) }
            if let sunset { sun(sunset, rising: false, column: column, blocks: blocks, height: height, k: k) }
            let nowY = now.flatMap { minute -> CGFloat? in
                let at = DayTimeRail.slot(minute)
                return at.column == column ? DayTimeRail.y(offset: at.offset, height: height) : nil
            }
            planArea(column, blocks: blocks, height: height, railWidth: railWidth)
            if let now, let nowY { nowIndicator(now).centered(at: nowY) }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func skyBand(_ column: Int, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.corner(max(2, theme.tileRadius - 1)), style: .continuous)
        return ZStack(alignment: .topLeading) {
            Color.clear.frame(height: height)
            if let sunrise { skyGlow(sunrise, rising: true, column: column, height: height) }
            if let sunset { skyGlow(sunset, rising: false, column: column, height: height) }
        }
        .clipShape(shape).padding(.leading, Self.labelWidth + 4).padding(.vertical, 6)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func skyGlow(_ minute: Int, rising: Bool, column: Int, height: CGFloat) -> some View {
        let at = DayTimeRail.slot(DayTimeRail.sunMinute(minute))
        if at.column == column {
            let y = DayTimeRail.y(offset: at.offset, height: height)
            let top = rising ? 0 : max(0, y - 22)
            let colors: [Color] = rising
                ? [theme.faint.opacity(0.24), theme.todayFill.opacity(0.16), Color.clear]
                : [Color.clear, theme.todayFill.opacity(0.18), theme.faint.opacity(0.24)]
            LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
                .frame(height: max(0, (rising ? min(height, y + 22) : height) - top)).offset(y: top)
        }
    }

    private func nowIndicator(_ minute: Int) -> some View {
        let sharp = theme.tileRadius == 0
        let pill = RoundedRectangle(cornerRadius: sharp ? 0 : 7, style: .continuous)
        return HStack(spacing: 0) {
            Text(TimePrefix.clockText(minute))
                .font(.system(size: Theme.daySmallSize - 0.5, weight: .semibold, design: Theme.monoDesign)).monospacedDigit()
                .foregroundStyle(theme.accent)
                .frame(width: Self.labelWidth - 2, height: 15)
                .background(theme.card.opacity(0.92), in: pill)
                .overlay(pill.fill(theme.todayFill))
                .overlay(pill.strokeBorder(theme.accent.opacity(sharp ? 0.85 : 0.45), lineWidth: sharp ? 1 : 0.75))
            Spacer().frame(width: 2)
            ZStack {
                if sharp {
                    Rectangle().fill(theme.accent.opacity(0.22)).frame(width: 9, height: 9).rotationEffect(.degrees(45))
                    Rectangle().fill(theme.accent).frame(width: 4.5, height: 4.5).rotationEffect(.degrees(45))
                } else {
                    Circle().fill(theme.accent.opacity(0.20)).frame(width: 10, height: 10)
                    Circle().fill(theme.accent).frame(width: 5, height: 5)
                }
            }
            .frame(width: 8, height: 10)
            Rectangle()
                .fill(LinearGradient(
                    stops: [
                        .init(color: theme.accent.opacity(sharp ? 0.90 : 0.78), location: 0),
                        .init(color: theme.accent.opacity(sharp ? 0.55 : 0.42), location: 0.45),
                        .init(color: theme.accent.opacity(sharp ? 0.18 : 0.10), location: 1),
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .frame(height: sharp ? 1.5 : 1.25)
        }
        .allowsHitTesting(false).accessibilityElement(children: .ignore)
        .accessibilityLabel("现在 \(TimePrefix.clockText(minute))")
    }

    @ViewBuilder
    private func sun(_ minute: Int, rising: Bool, column: Int, blocks: [RailPlan.Block], height: CGFloat, k: CGFloat) -> some View {
        let at = DayTimeRail.slot(DayTimeRail.sunMinute(minute))
        if at.column == column {
            let crowded = blocks.contains { RailPlan.overlaps($0, DayTimeRail.sunBand(minute)) }
            SunMark(minute: minute, rising: rising, k: crowded ? 1 : k, compact: crowded)
                .padding(.leading, Self.labelWidth + 4).centered(at: DayTimeRail.y(offset: at.offset, height: height))
        }
    }
}

extension DayTimeRailView {
    private func planArea(_ column: Int, blocks: [RailPlan.Block], height: CGFloat, railWidth: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let pt):
                            hover.column = column; hover.y = pt.y
                            let span = DayTimeRail.quickSpan(column: column, y: pt.y, height: height)
                            let key = RailHoverKey(column: column, start: span.start, end: span.end,
                                                   blocked: overlapsExisting(y: pt.y, blocks: blocks, height: height))
                            if hoverKey != key { hoverKey = key }
                        case .ended:
                            guard hover.column == column else { return }
                            hover.column = -1; hoverKey = nil
                        }
                    }
                    .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { tap in
                        let slot = DayTimeRail.quickSpan(column: column, y: tap.location.y, height: height)
                        store.planTime(start: slot.start, end: slot.end, day: dayKey)
                    })
                    .gesture(DragGesture(minimumDistance: 3).onChanged {
                        store.isDragging = true
                        picking = (column, $0.startLocation.y, $0.location.y)
                    }.onEnded { drag in
                        let span = DayTimeRail.span(column: column, from: drag.startLocation.y, to: drag.location.y, height: height)
                        picking = nil
                        store.isDragging = false
                        store.planTime(start: span.start, end: span.end, day: dayKey)
                    })

                if picking == nil, blockDrag == nil, hover.column == column,
                   !overlapsExisting(y: hover.y, blocks: blocks, height: height) {
                    ghost(DayTimeRail.quickSpan(column: column, y: hover.y, height: height), width: geo.size.width, height: height,
                          active: false)
                }

                ForEach(blocks) { block in
                    let inset = block.yields ? DayTimeRail.sunCompactWidth : 0
                    let lane = (geo.size.width - 1 - inset) / CGFloat(block.lanes)
                    let top = DayTimeRail.y(offset: block.top, height: height)
                    let rawHeight = max(8, DayTimeRail.y(offset: block.bottom, height: height) - top - 1)
                    let editing = store.isEditing(.day(dayKey), field: .title(block.task.id)) && block.first
                    let dragging = blockDrag?.taskID == block.task.id
                    let displayHeight = editing ? max(26, rawHeight) : rawHeight
                    RailBlockView(block: block, dayKey: dayKey, editing: editing, dragging: dragging,
                                  onFocus: { focus.prepare(FocusTimer.activeTask(from: block, dayKey: dayKey)) },
                                  onDragChanged: { mode, location, startLocation in
                                      handleBlockDragChanged(block: block, mode: mode, location: location, startLocation: startLocation,
                                                             height: height, railWidth: railWidth)
                                  },
                                  onDragEnded: commitBlockDrag)
                    .frame(width: max(1, lane - 2), height: displayHeight)
                    .offset(x: inset + lane * CGFloat(block.lane), y: top)
                    .zIndex(editing ? 30 : (dragging ? 20 : 1))
                }

                if let picking, picking.column == column {
                    let span = DayTimeRail.span(column: picking.column, from: picking.y0, to: picking.y1, height: height)
                    ghost(span, width: geo.size.width, height: height, active: true)
                }
            }
        }
        .frame(height: height).padding(.leading, Self.labelWidth + 4)
    }

    private func handleBlockDragChanged(block: RailPlan.Block, mode: RailDragMode, location: CGPoint, startLocation: CGPoint,
                                        height: CGFloat, railWidth: CGFloat) {
        let targetColumn = location.x < railWidth / 2 ? 0 : 1
        if blockDrag == nil {
            if !store.isEditing(.day(dayKey), field: .title(block.task.id)) { store.finishEditing() }
            store.isDragging = true
            let topY = DayTimeRail.y(offset: block.top, height: height)
            let grab = mode == .move ? (startLocation.y - topY) : 0
            blockDrag = BlockDrag(taskID: block.task.id, mode: mode, originalStart: block.span.start, originalEnd: block.resolvedEnd,
                                  grabOffset: grab, previewStart: block.span.start, previewEnd: block.resolvedEnd)
        }
        guard var drag = blockDrag, drag.taskID == block.task.id else { return }
        let updated: (start: Int, end: Int)
        switch drag.mode {
        case .move:
            updated = DayTimeRail.movedSpan(start: drag.originalStart, end: drag.originalEnd,
                                            column: targetColumn, y: location.y, grabOffset: drag.grabOffset, height: height)
        case .resize(let edge):
            updated = DayTimeRail.resizedSpan(start: drag.originalStart, end: drag.originalEnd,
                                              edge: edge, column: targetColumn, y: location.y, height: height)
        }
        (drag.previewStart, drag.previewEnd) = updated
        if drag != blockDrag { blockDrag = drag }
    }

    private func commitBlockDrag() {
        store.isDragging = false
        guard let drag = blockDrag else { return }
        blockDrag = nil
        if drag.previewStart != drag.originalStart || drag.previewEnd != drag.originalEnd {
            store.rescheduleTask(day: dayKey, id: drag.taskID, start: drag.previewStart, end: drag.previewEnd)
        }
    }

    private func overlapsExisting(y: CGFloat, blocks: [RailPlan.Block], height: CGFloat) -> Bool {
        blocks.contains { block in
            let top = DayTimeRail.y(offset: block.top, height: height) - 2
            let bottom = DayTimeRail.y(offset: block.bottom, height: height) + 2
            return y >= top && y <= bottom
        }
    }

    private func ghost(_ span: (start: Int, end: Int), width: CGFloat, height: CGFloat, active: Bool) -> some View {
        let offset = DayTimeRail.slot(span.start).offset
        let top = DayTimeRail.y(offset: offset, height: height)
        let bottom = DayTimeRail.y(offset: offset + span.end - span.start, height: height)
        let shape = RoundedRectangle(cornerRadius: theme.tileRadius, style: .continuous)
        return Text(TimePrefix.rangeText(span.start, span.end, "–"))
            .font(.system(size: active ? Theme.daySmallSize : Theme.smallSize, weight: active ? .semibold : .medium,
                          design: Theme.monoDesign)).monospacedDigit()
            .foregroundStyle(active ? theme.accent : theme.secondaryText)
            .lineLimit(1).minimumScaleFactor(active ? 0.8 : 1)
            .padding(.horizontal, 8).padding(.top, active ? 2 : 3)
            .frame(width: width - 1, height: max(8, bottom - top), alignment: .topLeading)
            .background((active ? theme.accent : theme.hover).opacity(active ? 0.10 : 0.45), in: shape)
            .overlay(shape.strokeBorder(active ? theme.accent : theme.divider,
                                        style: StrokeStyle(lineWidth: active ? 1 : 0.8, dash: [3, 2])))
            .offset(y: top)
            .allowsHitTesting(false)
    }
}

private struct RailBlockView: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject private var store: DataStore
    let block: RailPlan.Block
    let dayKey: String
    let editing: Bool
    let dragging: Bool
    let onFocus: () -> Void
    let onDragChanged: (_ mode: RailDragMode, _ location: CGPoint, _ startLocation: CGPoint) -> Void
    let onDragEnded: () -> Void

    @State private var hovered = false
    @State private var hoveredEdge: DayTimeRail.ResizeEdge?
    @State private var cursorPushed = false

    var body: some View {
        let done = block.task.done
        let tone = done ? theme.done : theme.railTone(for: DayTimeRail.period(block.startMinute))
        let title = block.span.title
        let displayTitle = block.first ? title : title + "（续）"
        let time = TimePrefix.rangeText(block.span.start, block.resolvedEnd, "–")
        let target = EditTarget.day(dayKey)
        let shape = RoundedRectangle(cornerRadius: theme.tileRadius, style: .continuous)
        let border: Color = (editing || dragging) ? theme.accent : (done ? theme.railDoneBorder : theme.railBorder)

        GeometryReader { geo in
            let layout = titleLayout(height: geo.size.height)
            let compact = layout.compact
            ZStack(alignment: .topTrailing) {
                HStack(alignment: compact ? .center : .top, spacing: 0) {
                    Rectangle().fill((editing || dragging ? theme.accent : tone).opacity(done ? 0.65 : 0.95)).frame(width: 3)
                    if block.first, geo.size.height >= 14 {
                        DoneCircle(done: done) {
                            store.toggle(target, id: block.task.id)
                        }
                        .padding(.leading, 4).padding(.top, compact ? 0 : 2.5)
                    }
                    Group {
                        if editing {
                            HStack(spacing: 5) {
                                TaskEditorView(initialText: store.editText ?? block.span.body, caretLine: nil, target: target, store: store,
                                               field: .title(block.task.id), fontSize: compact ? Theme.planTextSize : Theme.dayTextSize,
                                               fontWeight: .medium)
                                    .frame(height: max(18, geo.size.height - (compact ? 0 : 3)))
                                if geo.size.width >= 165 {
                                    timeText(time, size: Theme.smallSize, done: false).fixedSize().lineLimit(1)
                                }
                            }
                            .padding(.top, compact ? 0 : 3)
                        } else if compact {
                            HStack(spacing: 6) {
                                titleText(displayTitle, size: Theme.planTextSize, done: done).lineLimit(layout.lines)
                                Spacer(minLength: 4)
                                if geo.size.width >= 165 && (!hovered || dragging) {
                                    timeText(time, size: Theme.smallSize, done: done).lineLimit(1)
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 2) {
                                titleText(displayTitle, size: Theme.dayTextSize, done: done)
                                    .lineLimit(layout.lines)
                                timeText(time, size: Theme.daySmallSize, done: done).lineLimit(1)
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(.leading, block.first ? 2 : 6)
                    .padding(.trailing, hovered && !editing && !dragging ? 22 : 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: compact ? .leading : .topLeading)
                    .contentShape(Rectangle())
                    .gesture(
                        TapGesture(count: 2).onEnded {
                            if !editing { store.beginEditing(target, field: .title(block.task.id)) }
                        }.exclusively(before: TapGesture(count: 1).onEnded {
                            if !editing { onFocus() }
                        })
                    )
                    .simultaneousGesture(moveGesture)
                }

                if hovered && !editing && !dragging && block.first && geo.size.height >= 16 {
                    Button { store.removeTask(TaskReference(target: target, id: block.task.id)) } label: {
                        Image(systemName: "trash").font(.system(size: 8.5, weight: .semibold)).foregroundStyle(theme.secondaryText)
                            .frame(width: 16, height: 16)
                            .background(theme.railBlock.opacity(0.88),
                                        in: RoundedRectangle(cornerRadius: theme.corner(theme.badgeRadius + 1), style: .continuous))
                    }
                    .buttonStyle(.plain).help("删除此项（可撤销）")
                    .padding(.trailing, 4)
                    .padding(.top, compact ? max(0, (geo.size.height - 16) / 2) : 4)
                    .transition(.opacity)
                }
            }
        }
        .background(tone.opacity(done ? 0.09 : ((hovered || dragging) ? 0.27 : 0.20)))
        .background(theme.railBlock)
        .clipShape(shape)
        .overlay(shape.strokeBorder(border, lineWidth: (editing || dragging) ? theme.activeBorderWidth : theme.borderWidth))
        .shadow(color: (editing || dragging) ? theme.tileShadow : .clear,
                radius: (editing || dragging) ? (theme.shadowRadius == 0 ? 0 : 4) : 0,
                x: (editing || dragging) ? theme.shadowOffset.width : 0,
                y: (editing || dragging) ? (theme.shadowRadius == 0 ? theme.shadowOffset.height : 1) : 0)
        .overlay {
            GeometryReader { geo in
                if geo.size.height >= 20 {
                    let outset: CGFloat = editing ? 6 : 0
                    VStack(spacing: 0) {
                        if block.first { resizeHandle(.top, width: geo.size.width, outset: outset) }
                        Spacer(minLength: 0)
                        resizeHandle(.bottom, width: geo.size.width, outset: outset)
                    }
                    .padding(.vertical, -outset)
                }
            }
        }
        .onHover { hovered = $0 }
        .onDisappear { hoveredEdge = nil; setResizeCursor(false); if editing { store.keepsEditing = false } }
        .animation(.spring(response: 0.26, dampingFraction: 0.78), value: done)
        .animation(.easeOut(duration: 0.14), value: hovered)
        .help("\(time) \(title)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(time) \(title)\(done ? "，已完成" : "")")
    }

    private func setResizeCursor(_ active: Bool) {
        guard active != cursorPushed else { return }
        cursorPushed = active
        if active { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("rail"))
            .onChanged { if !editing, block.first { onDragChanged(.move, $0.location, $0.startLocation) } }
            .onEnded { _ in if !editing, block.first { onDragEnded() } }
    }

    private func resizeHandle(_ edge: DayTimeRail.ResizeEdge, width: CGFloat, outset: CGFloat) -> some View {
        ZStack(alignment: edge == .top ? .bottom : .top) {
            Color.clear
            if hoveredEdge == edge {
                RoundedRectangle(cornerRadius: theme.corner(1), style: .continuous)
                    .fill(theme.accent.opacity(0.75))
                    .frame(width: min(22, max(10, width * 0.22)), height: 2)
                    .padding(edge == .top ? .bottom : .top, 1.5)
            }
        }
        .frame(maxWidth: .infinity).frame(height: 5 + outset).contentShape(Rectangle())
        .onHover { inside in
            if inside {
                hoveredEdge = edge
                setResizeCursor(true)
            } else if hoveredEdge == edge {
                hoveredEdge = nil
                setResizeCursor(false)
            }
            if editing { store.keepsEditing = inside }
        }
        .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .named("rail"))
            .onChanged { onDragChanged(.resize(edge), $0.location, $0.startLocation) }
            .onEnded { _ in onDragEnded() })
    }

    private func titleText(_ text: String, size: CGFloat, done: Bool) -> some View {
        Text(text).font(.system(size: size, weight: .medium, design: theme.bodyDesign))
            .strikethrough(done, color: theme.doneText).foregroundStyle(done ? theme.doneText : theme.text)
    }

    private func titleLayout(height: CGFloat) -> (compact: Bool, lines: Int) {
        func lineHeight(_ size: CGFloat, weight: NSFont.Weight = .medium) -> CGFloat {
            let font = theme.nsFont(size: size, weight: weight)
            return (font.ascender - font.descender + font.leading).rounded(.up)
        }
        let stackedLines = Int((height - 6 - lineHeight(Theme.daySmallSize, weight: .regular)) / lineHeight(Theme.dayTextSize))
        if stackedLines >= 2 { return (false, stackedLines) }
        return (true, max(1, Int(height / lineHeight(Theme.planTextSize))))
    }

    private func timeText(_ value: String, size: CGFloat, done: Bool) -> some View {
        Text(value).font(.system(size: size, design: Theme.monoDesign)).monospacedDigit()
            .foregroundStyle(done ? theme.doneText : theme.timeText)
    }
}

private extension View {
    func centered(at y: CGFloat) -> some View {
        alignmentGuide(.top) { $0[VerticalAlignment.center] - y }
    }
}
