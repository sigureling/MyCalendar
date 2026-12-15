import SwiftUI

struct TitleBarView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject var store: DataStore
    @EnvironmentObject var reminders: TimeBoxReminder
    @EnvironmentObject var focus: FocusSession
    let weather: WeatherKind?

    @State private var showPicker = false
    @State private var showStyles = false

    var body: some View {
        let month = Dates.parts(store.displayMonth)
        let heading = store.selectedDay.map(Dates.dayHeading)
        HStack(spacing: 8) {
            if heading != nil {
                Button { store.showMonth(direction: -1) } label: {
                    Image(systemName: "chevron.left").frame(width: 22, height: 22)
                }
                .help("返回月历").accessibilityLabel("返回月历")
            }
            Button {
                store.finishEditing()
                showPicker = true
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(verbatim: "\(month.year)年")
                        .font(.system(size: Theme.titleYearSize, weight: .medium, design: Theme.monoDesign))
                        .foregroundStyle(theme.secondaryText)
                    Text(heading?.date ?? "\(month.month)月")
                        .font(.system(size: Theme.titleSize, weight: theme.titleWeight, design: theme.titleDesign))
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(theme.secondaryText)
                }
                .monospacedDigit().contentTransition(reduceMotion ? .opacity : .numericText())
                .animation(.easeOut(duration: 0.18), value: store.displayMonth)
            }
            .help(referenceHelp)
            .popover(isPresented: $showPicker, arrowEdge: .bottom) {
                MonthPickerView(displayMonth: store.displayMonth) { picked in
                    store.goToMonth(picked)
                    showPicker = false
                }.environment(\.theme, theme)
            }
            if let heading {
                Text(heading.weekday).foregroundStyle(theme.secondaryText)
                if let weather {
                    Hairline(vertical: true).frame(height: 14)
                    WeatherIcon(kind: weather, size: 18)
                    Text(weather.label).foregroundStyle(theme.secondaryText)
                }
            }
            if !store.navigation.shows(store.today) {
                Button("今天") { store.goToToday() }
                    .fontWeight(.semibold).foregroundStyle(theme.accent)
                    .padding(.horizontal, 7).frame(height: 21)
                    .background(theme.todayFill, in: RoundedRectangle(cornerRadius: theme.badgeRadius))
            }
            Spacer(minLength: 0)
            SaveFailureBadge(saver: store.saver)
            if heading == nil, focus.isRunning {
                Button { store.openDay(focus.boundTask?.dayKey ?? store.todayKey) } label: {
                    Label("计时中", systemImage: "hourglass").foregroundStyle(theme.accent)
                        .padding(.horizontal, 5).frame(height: 22)
                }
            }
            if let active = reminders.active {
                Button { reminders.dismiss() } label: {
                    Label(active.text, systemImage: "clock.fill").padding(.horizontal, 7).frame(height: 22)
                        .background(theme.todayFill, in: RoundedRectangle(cornerRadius: theme.badgeRadius))
                }
                .frame(maxWidth: 170, alignment: .trailing).help(active.text)
            }
            Button {
                store.finishEditing()
                showStyles = true
            } label: {
                HStack(spacing: 3) {
                    Circle().fill(theme.accent)
                    Circle().fill(theme.done)
                    Circle().fill(theme.weekend)
                }
                .frame(width: 27, height: 7).padding(7)
            }
            .help("视觉风格 · \(theme.style.title)").accessibilityLabel("视觉风格")
            .popover(isPresented: $showStyles, arrowEdge: .bottom) {
                ThemePickerView(store: store).environment(\.theme, theme)
            }
        }
        .font(.system(size: Theme.labelSize, weight: .medium, design: theme.bodyDesign))
        .lineLimit(1).foregroundStyle(theme.text).buttonStyle(CalendarButtonStyle())
        .frame(height: Theme.titleBarHeight)
        .animation(.easeOut(duration: 0.16), value: focus.isRunning)
        .animation(.easeOut(duration: 0.16), value: reminders.active?.id)
    }

    private var referenceHelp: String {
        guard let ref = store.data.settings.referenceDate.flatMap(Dates.date(fromKey:)) else { return "年月" }
        return "周数基准 · \(Dates.monthTitle(ref))"
    }
}

private struct CalendarButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    @State private var hovered = false
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
        configuration.label
            .foregroundStyle(hovered || selected ? theme.accent : theme.text)
            .background(selected ? theme.todayFill : hovered ? theme.hover : Color.clear, in: shape)
            .overlay(shape.strokeBorder(selected ? theme.accent : Color.clear, lineWidth: theme.borderWidth))
            .opacity(configuration.isPressed ? 0.65 : 1)
            .contentShape(Rectangle()).onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: hovered)
    }
}

struct MonthPickerView: View {
    @Environment(\.theme) private var theme
    let displayMonth: Date
    let onPick: (Date) -> Void
    @State private var yearOffset = 0

    var body: some View {
        let current = Dates.parts(displayMonth)
        let year = current.year + yearOffset
        VStack(spacing: 10) {
            HStack {
                Button { yearOffset -= 1 } label: { Image(systemName: "chevron.left").frame(width: 24, height: 24) }
                    .accessibilityLabel("上一年")
                Spacer()
                Text(verbatim: "\(year)年").fontWeight(.semibold).foregroundStyle(theme.text)
                Spacer()
                Button { yearOffset += 1 } label: { Image(systemName: "chevron.right").frame(width: 24, height: 24) }
                    .accessibilityLabel("下一年")
            }
            .buttonStyle(CalendarButtonStyle())

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(1...12, id: \.self) { month in
                    Button {
                        if let date = Dates.calendar.date(from: DateComponents(year: year, month: month, day: 1)) {
                            onPick(date)
                        }
                    } label: {
                        Text("\(month)月").frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(CalendarButtonStyle(selected: yearOffset == 0 && month == current.month))
                }
            }
        }
        .font(.system(size: Theme.dayTextSize, design: Theme.monoDesign))
        .padding(14).frame(width: 240).background(theme.card)
    }
}

private struct SaveFailureBadge: View {
    @Environment(\.theme) private var theme
    @ObservedObject var saver: SavePipeline

    var body: some View {
        if let error = saver.failure {
            Text("保存失败").font(.system(size: Theme.smallSize, design: theme.bodyDesign)).foregroundStyle(theme.accent).help(error)
        }
    }
}
