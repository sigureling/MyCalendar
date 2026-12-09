import SwiftUI

struct CalendarRootView: View {
    @StateObject private var rain: AmbientPlayer
    @StateObject private var focus: FocusSession
    @ObservedObject var environment: EnvironmentProvider
    @EnvironmentObject var store: DataStore

    @MainActor init(environment: EnvironmentProvider) {
        let player = AmbientPlayer()
        _rain = StateObject(wrappedValue: player)
        _focus = StateObject(wrappedValue: FocusSession(rain: player))
        self.environment = environment
    }

    var body: some View {
        let theme = Theme.style(store.data.settings.style)
        let shape = RoundedRectangle(cornerRadius: theme.windowRadius, style: .continuous)
        let hasGutter = store.data.settings.referenceDate != nil
        let leadingInset: CGFloat = hasGutter ? GridLayout.weekInset : 0
        VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
            TitleBarView()
                .padding(.leading, leadingInset)
            PlanBarView()
                .padding(.leading, leadingInset)
            ZStack {
                if let day = store.selectedDay {
                    let (sun, night) = environment.dayEnvironment(dayKey: day, now: Dates.now())
                    DayView(dayKey: day, sunrise: sun.sunrise, sunset: sun.sunset,
                            weather: environment.weather[day], night: night)
                        .padding(.leading, leadingInset)
                        .transition(.pageSlide(store))
                } else {
                    VStack(spacing: 4) {
                        WeekHeaderView(showsWeekColumn: hasGutter)
                        MonthGridView(environment: environment).frame(maxHeight: .infinity)
                    }
                    .padding(.top, 2).transition(.pageSlide(store))
                }
            }
            .frame(maxHeight: .infinity).clipped().animation(PageSlide.animation, value: store.selectedDay)
        }
        .padding(.horizontal, Theme.outerPaddingH).padding(.vertical, Theme.outerPaddingV)
        .background(shape.fill(theme.card))
        .overlay(shape.strokeBorder(theme.windowBorder, lineWidth: theme.windowBorderWidth))
        .animation(.easeInOut(duration: 0.22), value: store.data.settings.style)
        .preferredColorScheme(theme.isDark ? .dark : .light)
        .onAppear { CalendarIntegrations.setTheme(theme.style) }
        .onChange(of: store.data.settings.style) { _, next in
            CalendarIntegrations.setTheme(next ?? .standard)
        }
        .onChange(of: store.todayKey) { _, key in environment.refresh(dayKey: key) }
        .environment(\.theme, theme).environmentObject(rain).environmentObject(focus)
    }
}

struct WeekHeaderView: View {
    @Environment(\.theme) private var theme
    let showsWeekColumn: Bool

    var body: some View {
        HStack(spacing: GridLayout.spacing) {
            if showsWeekColumn {
                Text("周").font(.system(size: Theme.labelSize, weight: .semibold, design: Theme.monoDesign))
                    .foregroundStyle(theme.labelText).frame(width: GridLayout.gutterWidth)
            }
            ForEach(0..<7, id: \.self) { i in
                Text(Dates.weekdayNames[i]).font(.system(size: Theme.labelSize, weight: .semibold, design: Theme.monoDesign))
                    .tracking(theme.weekTracking)
                    .foregroundStyle(i >= 5 ? theme.weekend.opacity(0.85) : theme.labelText).frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 2)
    }
}
