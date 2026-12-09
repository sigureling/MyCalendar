import SwiftUI

struct DayView: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject var store: DataStore
    let dayKey: String
    var sunrise: Int? = nil
    var sunset: Int? = nil
    var weather: WeatherKind? = nil
    var night = false

    var body: some View {
        GeometryReader { geo in
            let side = PlanLayout.sideWidth(gridWidth: geo.size.width, gap: Theme.sectionSpacing)
            VStack(spacing: Theme.sectionSpacing) {
                header.frame(maxWidth: .infinity)
                HStack(alignment: .top, spacing: Theme.sectionSpacing) {
                    DayTimeRailView(dayKey: dayKey, sunrise: sunrise, sunset: sunset)
                    VStack(spacing: Theme.sectionSpacing) {
                        GeometryReader { upper in
                            let half = max(0, (upper.size.height - Theme.sectionSpacing) / 2)
                            VStack(spacing: Theme.sectionSpacing) {
                                DayNotePanelView(dayKey: dayKey).frame(height: half)
                                FocusPanelView(dayKey: dayKey).frame(height: half)
                            }
                        }
                        AmbientControl(night: night)
                        IntegrationDock(items: CalendarIntegrations.dockItems)
                    }
                    .frame(width: side)
                }
            }
        }
        .foregroundStyle(theme.text)
    }

    private var header: some View {
        let heading = Dates.dayHeading(dayKey)
        let shape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
        return HStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(heading.date).font(.system(size: Theme.dayHeaderSize, weight: .semibold, design: theme.titleDesign)).monospacedDigit()
                Text(heading.weekday).font(.system(size: Theme.dayTextSize, weight: .medium, design: Theme.monoDesign))
                    .foregroundStyle(theme.secondaryText)
            }
            if let weather {
                Hairline(vertical: true).frame(height: 15)
                HStack(spacing: 5) {
                    WeatherIcon(kind: weather, size: 18)
                    Text(weather.label).font(.system(size: Theme.daySmallSize, weight: .medium, design: theme.bodyDesign))
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 5.5).background {
            shape.fill(theme.headerChip).themeShadow(theme)
        }
        .overlay(shape.strokeBorder(theme.tileBorder, lineWidth: theme.borderWidth))
    }
}
