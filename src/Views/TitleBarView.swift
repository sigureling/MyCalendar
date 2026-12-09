import SwiftUI

struct TitleBarView: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject var store: DataStore
    var body: some View {
        TitleContent(month: store.displayMonth, reference: store.data.settings.referenceDate,
                     style: theme.style, inDay: store.selectedDay != nil, store: store).equatable()
    }
}

private struct TitleContent: View, @MainActor Equatable {
    @Environment(\.theme) private var theme
    let month: Date
    let reference: String?
    let style: VisualStyle
    let inDay: Bool
    let store: DataStore
    @EnvironmentObject var reminders: TimeBoxReminder
    @EnvironmentObject var focus: FocusSession
    @State private var showPicker = false
    @State private var showStyles = false
    @State private var hovered = false
    @State private var styleHovered = false
    @State private var focusHovered = false
    @State private var reminderHovered = false

    var body: some View {
        let monthParts = Dates.parts(month)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button {
                store.finishEditing()
                showPicker = true
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(verbatim: "\(monthParts.year)年")
                        .font(.system(size: Theme.titleYearSize, weight: .medium, design: Theme.monoDesign))
                        .monospacedDigit().foregroundStyle(theme.secondaryText)
                        .contentTransition(.numericText())
                    Text("\(monthParts.month)月").font(.system(size: Theme.titleSize, weight: theme.titleWeight, design: theme.titleDesign))
                        .monospacedDigit().foregroundStyle(theme.text)
                        .contentTransition(.numericText())
                    if hovered {
                        Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).foregroundStyle(theme.secondaryText)
                            .transition(.opacity.combined(with: .scale(scale: 0.8)))
                    }
                }
                .contentShape(Rectangle())
                .animation(.snappy(duration: 0.24), value: month)
                .animation(.easeOut(duration: 0.14), value: hovered)
            }
            .buttonStyle(.plain)
            .onHover { hovered = $0 }
            .popover(isPresented: $showPicker, arrowEdge: .bottom) {
                MonthPickerView(displayMonth: month) { picked in
                    store.goToMonth(picked)
                    showPicker = false
                }
                .environment(\.theme, theme)
            }

            if let reference = referenceText, hovered {
                Text(reference).font(.system(size: Theme.labelSize, design: theme.bodyDesign)).foregroundStyle(theme.secondaryText)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            SaveFailureBadge(saver: store.saver)
            focusBanner
            timeBoxBanner
            styleButton
        }
        .frame(height: Theme.titleBarHeight)
        .animation(.easeOut(duration: 0.14), value: hovered)
        .animation(.easeOut(duration: 0.16), value: focus.isRunning)
        .animation(.spring(response: 0.28, dampingFraction: 0.78), value: reminders.active?.id)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.month == rhs.month && lhs.reference == rhs.reference && lhs.style == rhs.style && lhs.inDay == rhs.inDay
    }

    private var styleButton: some View {
        let shape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
        return Button {
            store.finishEditing()
            showStyles = true
        } label: {
            HStack(spacing: styleHovered ? 4 : 3) {
                Circle().fill(theme.accent).frame(width: 5, height: 5)
                Circle().fill(theme.done).frame(width: 5, height: 5)
                Circle().fill(theme.weekend).frame(width: 5, height: 5)
            }
            .padding(.horizontal, 7).padding(.vertical, 5).background(styleHovered ? theme.hover : Color.clear, in: shape)
            .overlay(shape.strokeBorder(styleHovered ? theme.divider : Color.clear, lineWidth: 0.5)).contentShape(Rectangle())
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: styleHovered)
        }
        .buttonStyle(.plain).onHover { styleHovered = $0 }
        .help("切换视觉风格：\(style.title)").accessibilityLabel("切换视觉风格").popover(isPresented: $showStyles, arrowEdge: .bottom) {
            ThemePickerView(store: store).environment(\.theme, theme)
        }
    }

    @ViewBuilder private var focusBanner: some View {
        if !inDay, focus.isRunning {
            let shape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
            Button {
                store.openDay(focus.boundTask?.dayKey ?? store.todayKey)
            } label: {
                HStack(spacing: 4) {
                    Circle().fill(theme.accent).frame(width: 5, height: 5)
                    Text("计时中")
                        .font(.system(size: Theme.smallSize, weight: .semibold, design: Theme.monoDesign))
                        .foregroundStyle(theme.accent)
                }
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(shape.fill(focusHovered ? theme.hover : theme.todayFill))
                .overlay(shape.strokeBorder(theme.todayBorder.opacity(focusHovered ? 1 : 0.6), lineWidth: focusHovered ? 0.8 : 0.5))
            }
            .buttonStyle(.plain)
            .onHover { focusHovered = $0 }
            .animation(.easeOut(duration: 0.14), value: focusHovered)
            .help("沙漏计时中")
            .transition(.opacity)
        }
    }

    @ViewBuilder private var timeBoxBanner: some View {
        if let active = reminders.active {
            let shape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
            Button { reminders.dismiss() } label: {
                HStack(spacing: 3) {
                    Image(systemName: "clock.fill").font(.system(size: Theme.smallSize, weight: .semibold)).foregroundStyle(theme.accent)
                    Text(active.text).font(.system(size: Theme.smallSize, weight: .medium, design: theme.bodyDesign))
                        .foregroundStyle(theme.text).lineLimit(1).truncationMode(.tail)
                }
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(shape.fill(reminderHovered ? theme.hover : theme.todayFill))
                .overlay(shape.strokeBorder(theme.todayBorder, lineWidth: reminderHovered ? 0.8 : 0.5))
            }
            .buttonStyle(.plain).frame(maxWidth: 170, alignment: .trailing)
            .onHover { reminderHovered = $0 }
            .animation(.easeOut(duration: 0.14), value: reminderHovered)
            .help("时间箱：\(active.text)")
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private var referenceText: String? {
        guard let ref = reference.flatMap(Dates.date(fromKey:)) else { return nil }
        return "距 \(Dates.monthTitle(ref))"
    }
}

struct MonthPickerView: View {
    @Environment(\.theme) private var theme
    let displayMonth: Date
    let onPick: (Date) -> Void

    @State private var yearOffset = 0
    @State private var hoveredStep: Int?
    @State private var hoveredMonth: Int?
    private var year: Int { Dates.year(displayMonth) + yearOffset }

    var body: some View {
        let currentMonth = Dates.month(displayMonth)
        VStack(spacing: 10) {
            HStack {
                stepButton("chevron.left", tag: -1) { yearOffset -= 1 }
                Spacer()
                Text("\(year)年").font(.system(size: Theme.titleYearSize, weight: .semibold, design: Theme.monoDesign))
                    .monospacedDigit().foregroundStyle(theme.text)
                Spacer()
                stepButton("chevron.right", tag: 1) { yearOffset += 1 }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(1...12, id: \.self) { m in
                    monthButton(m, currentMonth: currentMonth)
                }
            }
        }
        .padding(14).frame(width: 240).background(theme.popoverBackground)
    }

    private func stepButton(_ icon: String, tag: Int, action: @escaping () -> Void) -> some View {
        let isHovered = hoveredStep == tag
        let shape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
        return Button(action: action) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold)).frame(width: 22, height: 22)
                .background(shape.fill(isHovered ? theme.hover : Color.clear))
                .overlay(shape.strokeBorder(isHovered ? theme.divider : Color.clear, lineWidth: 0.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(isHovered ? theme.accent : theme.text)
        .onHover { inside in
            if inside { hoveredStep = tag } else if hoveredStep == tag { hoveredStep = nil }
        }
        .animation(.easeOut(duration: 0.14), value: isHovered)
    }

    private func monthButton(_ m: Int, currentMonth: Int) -> some View {
        let isCurrent = m == currentMonth && yearOffset == 0
        let isHovered = hoveredMonth == m
        let shape = RoundedRectangle(cornerRadius: theme.tileRadius, style: .continuous)
        return Button {
            if let d = Dates.calendar.date(from: DateComponents(year: year, month: m, day: 1)) {
                onPick(d)
            }
        } label: {
            Text("\(m)月").font(.system(size: Theme.dayNumberSize, weight: isCurrent ? .semibold : .regular,
                              design: Theme.monoDesign)).monospacedDigit().frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(shape.fill(isCurrent ? theme.todayFill : (isHovered ? theme.hover : Color.clear)))
                .overlay(shape.strokeBorder(isCurrent ? theme.todayBorder : (isHovered ? theme.divider : Color.clear), lineWidth: 0.75))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(theme.text)
        .onHover { inside in
            if inside { hoveredMonth = m } else if hoveredMonth == m { hoveredMonth = nil }
        }
        .animation(.easeOut(duration: 0.14), value: isHovered)
    }
}

private struct SaveFailureBadge: View {
    @Environment(\.theme) private var theme
    @ObservedObject var saver: SavePipeline

    var body: some View {
        if let error = saver.failure {
            Text("保存失败").font(.system(size: Theme.smallSize, design: theme.bodyDesign)).foregroundStyle(theme.missed).help(error)
        }
    }
}
