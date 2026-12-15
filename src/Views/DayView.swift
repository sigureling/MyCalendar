import SwiftUI

struct DayView: View {
    @Environment(\.theme) private var theme
    let dayKey: String
    let sunrise: Int?
    let sunset: Int?
    let night: Bool

    var body: some View {
        GeometryReader { geo in
            let side = PlanLayout.sideWidth(gridWidth: geo.size.width, gap: Theme.sectionSpacing)
            HStack(alignment: .top, spacing: Theme.sectionSpacing) {
                DayTimeRailView(dayKey: dayKey, sunrise: sunrise, sunset: sunset)
                VStack(spacing: Theme.sectionSpacing) {
                    DayNotePanelView(dayKey: dayKey)
                    FocusPanelView(dayKey: dayKey)
                    AmbientControl(night: night)
                    IntegrationDock(items: CalendarIntegrations.dockItems(style: theme.style))
                }
                .frame(width: side)
            }
        }
        .foregroundStyle(theme.text)
    }
}
