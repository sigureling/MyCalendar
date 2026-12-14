import SwiftUI

struct MonthGridView: View {
    @Environment(\.theme) private var theme
    @ObservedObject var environment: EnvironmentProvider
    @EnvironmentObject var store: DataStore
    @EnvironmentObject var holidays: HolidayProvider
    @State private var cache = MonthGridCache()

    var body: some View {
        let month = cache.grid(month: store.displayMonth, today: store.todayKey, data: store.data, holidays: holidays.marks)
        GeometryReader { geo in
            let grid = GridLayout(size: geo.size, rows: month.rows, gutter: !month.weekOffsets.isEmpty)
            VStack(spacing: GridLayout.spacing) {
                ForEach(0..<month.rows, id: \.self) { row in
                    HStack(spacing: GridLayout.spacing) {
                        if !month.weekOffsets.isEmpty {
                            WeekLabel(offset: month.weekOffsets[row])
                                .frame(width: GridLayout.gutterWidth, height: grid.cellHeight, alignment: .top)
                        }
                        ForEach(0..<7, id: \.self) { col in
                            let day = month.days[row * 7 + col]
                            DayCellView(model: day, store: store, weather: environment.weather[day.key],
                                        weatherHelp: environment.weatherHelp(dayKey: day.key),
                                        style: theme.style).equatable().frame(width: grid.cellWidth, height: grid.cellHeight)
                        }
                    }
                }
            }
            .id(store.displayMonth).transition(.pageSlide(store))
        }
        .clipped().animation(PageSlide.animation, value: store.displayMonth).onAppear { loadHolidays(month) }
        .onChange(of: store.displayMonth) { _, _ in loadHolidays(month) }
    }

    private func loadHolidays(_ month: MonthGrid) {
        guard let firstKey = month.days.first?.key, let lastKey = month.days.last?.key,
              let first = Dates.date(fromKey: firstKey), let last = Dates.date(fromKey: lastKey) else { return }
        holidays.load(from: first, to: last)
    }
}

private final class MonthGridCache {
    private var month: Date?, today: String?, reference: String?
    private var days: [String: [TaskItem]] = [:], birthdays: [Birthday] = []
    private var notes: [String: String] = [:], holidays: [String: HolidayMark] = [:]
    private var grid: MonthGrid?

    func grid(month: Date, today: String, data: CalendarData, holidays: [String: HolidayMark]) -> MonthGrid {
        if let grid, self.month == month, self.today == today, reference == data.settings.referenceDate,
           days == data.days, birthdays == data.birthdays, notes == data.notes, self.holidays == holidays { return grid }
        self.month = month; self.today = today; reference = data.settings.referenceDate
        days = data.days; birthdays = data.birthdays; notes = data.notes; self.holidays = holidays
        let next = MonthModel.grid(displayMonth: month, todayKey: today, data: data, holidays: holidays)
        grid = next
        return next
    }
}

struct WeekLabel: View {
    @Environment(\.theme) private var theme
    let offset: Int

    var body: some View {
        let text = switch offset {
        case 0: "0"
        case 1...: "+\(offset)"
        default: "−\(-offset)"
        }
        Text(text).font(.system(size: Theme.smallSize, weight: offset == 0 ? .semibold : .medium,
                          design: Theme.monoDesign)).foregroundStyle(offset == 0 ? theme.accent : theme.secondaryText)
            .monospacedDigit().padding(.horizontal, offset == 0 ? 5 : 0).padding(.vertical, offset == 0 ? 1.5 : 0)
            .background(offset == 0 ? theme.todayFill : Color.clear,
                        in: RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous))
            .padding(.top, GridLayout.cellPaddingTop + 1.5)
    }
}

struct DayCellView: View {
    @Environment(\.theme) private var theme
    let model: DayModel
    let store: DataStore
    var weather: WeatherKind? = nil
    var weatherHelp: String? = nil
    var style: VisualStyle = .standard

    @State private var hovered = false

    private var helpText: String {
        [weatherHelp, model.agenda.isEmpty ? nil : model.agenda.map { ($0.task.done ? "✓ " : "• ") + $0.text }.joined(separator: "\n")]
            .compactMap { $0 }.joined(separator: "\n")
    }

    var body: some View {
        cell
            .onHover { hovered = $0 }
            .onTapGesture(count: 2) { store.openDay(model.key) }
            .help(helpText)
    }

    private var cell: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if !model.note.isEmpty {
                    Text(model.note)
                        .font(.system(size: Theme.smallSize + 1.5, design: theme.bodyDesign))
                        .foregroundStyle(theme.text)
                        .lineSpacing(2)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if !model.agenda.isEmpty {
                agendaMark
            }
        }
        .opacity(model.inMonth ? 1 : theme.outMonthOpacity)
        .padding(.horizontal, Theme.cellPaddingH)
        .padding(.top, GridLayout.cellPaddingTop)
        .padding(.bottom, GridLayout.cellPaddingBottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(background)
        .contentShape(Rectangle())
    }

    private var agendaMark: some View {
        let allDone = model.agenda.allSatisfy(\.task.done)
        let tone = allDone ? theme.done : theme.railTone
        let dotRadius: CGFloat = theme.corner(1.75)
        let barRadius: CGFloat = theme.corner(1.5)
        return HStack(spacing: 2.5) {
            RoundedRectangle(cornerRadius: dotRadius, style: .continuous)
                .fill(tone.opacity(allDone ? 0.78 : 0.85))
                .frame(width: 3.5, height: 3.5)
            RoundedRectangle(cornerRadius: barRadius, style: .continuous)
                .fill(tone.opacity(allDone ? 0.45 : 0.55))
                .frame(width: 11, height: 3)
        }
        .padding(.bottom, 1)
        .allowsHitTesting(false)
    }

    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: theme.tileRadius, style: .continuous)
        let border = model.isToday
            ? theme.accent
            : (hovered && model.inMonth
                ? theme.accent.opacity(0.45)
                : (model.inMonth ? theme.tileBorder : theme.outMonthBorder))
        return ZStack {
            shape.fill(model.inMonth ? theme.tile : theme.outMonthTile)
            if model.isRest {
                shape.fill(theme.restTint)
            }
            if model.isToday {
                shape.fill(theme.todayFill)
            }
            if hovered {
                shape.fill(theme.hover.opacity(0.55))
            }
            shape.strokeBorder(border, lineWidth: model.isToday ? Theme.todayBorderWidth : theme.borderWidth)
        }
        .themeShadow(theme)
        .animation(.easeOut(duration: 0.14), value: hovered)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 5) {
            dayNumber
            if let sub = model.subtext {
                Text(sub)
                    .font(.system(size: Theme.smallSize, weight: model.isHoliday ? .medium : .regular, design: theme.bodyDesign))
                    .foregroundStyle(model.isHoliday ? theme.weekend : theme.secondaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if let weather {
                WeatherIcon(kind: weather, size: 19).frame(height: GridLayout.dayRowHeight)
            }
        }
        .frame(height: GridLayout.dayRowHeight)
    }

    private var dayNumber: some View {
        Text("\(model.day)")
            .font(.system(size: model.isToday ? Theme.todayNumberSize : Theme.dayNumberSize,
                          weight: model.isToday ? .bold : .semibold, design: Theme.monoDesign))
            .monospacedDigit()
            .foregroundStyle(model.isToday ? theme.onAccent : model.isRest ? theme.weekend : theme.text)
            .frame(width: model.isToday ? Theme.todayCircleSize : nil,
                   height: model.isToday ? Theme.todayCircleSize : nil)
            .background {
                if model.isToday {
                    RoundedRectangle(cornerRadius: theme.corner(theme.badgeRadius + 1), style: .continuous)
                        .fill(theme.accent)
                }
            }
    }
}

extension DayCellView: @MainActor Equatable {
    static func == (lhs: DayCellView, rhs: DayCellView) -> Bool {
        lhs.model == rhs.model && lhs.weather == rhs.weather && lhs.weatherHelp == rhs.weatherHelp
            && lhs.style == rhs.style
    }
}
