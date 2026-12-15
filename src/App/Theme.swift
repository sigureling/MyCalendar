import AppKit
import SwiftUI

struct Theme: Equatable, Sendable {
    struct SunTone: Sendable {
        let disc: Gradient
        let ray: Color
        let water: Color
        let glow: Color
        let ink: Color
    }

    let style: VisualStyle
    let card: LinearGradient
    let tile: Color
    let outMonthTile: Color
    let planTile: Color
    let tileBorder: Color
    let outMonthBorder: Color
    let windowBorder: Color
    let windowBorderWidth: CGFloat
    let windowRadius: CGFloat
    let tileRadius: CGFloat
    var badgeRadius: CGFloat { min(tileRadius, 2) }
    var activeBorderWidth: CGFloat { borderWidth > 0.8 ? 1.8 : 1.25 }
    func corner(_ value: CGFloat) -> CGFloat { tileRadius == 0 ? 0 : value }
    static let checkCornerRatio: CGFloat = 0.22
    static let todayBorderWidth: CGFloat = 1.5
    static let monoDesign: Font.Design = .monospaced
    var nsText: NSColor { NSColor(text) }
    let borderWidth: CGFloat
    let tileShadow: Color
    let shadowRadius: CGFloat
    let shadowOffset: CGSize
    let outMonthOpacity: Double

    let divider: Color
    let restTint: Color
    let todayFill: Color
    let hover: Color
    let controlFill: Color
    let text: Color
    let secondaryText: Color
    let labelText: Color
    let doneText: Color
    let timeText: Color
    let faint: Color
    let weekend: Color
    let done: Color
    let accent: Color
    let onAccent: Color
    let popoverBackground: Color

    let sunFlat: Color
    let cloudFlat: Color
    let cloudOvercast: Color
    let cloudStorm: Color
    let fogBand: Color
    let rainDrop: Color
    let snowFlake: Color
    let blush: Color
    let sunrise: SunTone
    let sunset: SunTone

    let railTone: Color
    let railNight: Color
    let railMorning: Color
    let railAfternoon: Color
    let railEvening: Color
    let headerChip: Color
    let railBlock: Color
    let railBorder: Color
    let railDoneBorder: Color
    let dockRing: Color
    let tickHour: Color
    let tickMajorHour: Color

    let cozyWall: LinearGradient
    let cozyNight: Gradient
    let cozyFrame: Color
    let cozySill: Color
    let cozyMoon: Color
    let cozyDay: Gradient
    let cozyRain: Color
    let cozySteam: Color
    let cozyPot: Color
    let cozyShadow: Color

    let titleDesign: Font.Design
    let bodyDesign: Font.Design
    let titleWeight: Font.Weight
    let labelTracking: CGFloat
    let weekTracking: CGFloat

    static func == (lhs: Theme, rhs: Theme) -> Bool { lhs.style == rhs.style }

    func nsFont(size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        let design: NSFontDescriptor.SystemDesign = switch bodyDesign {
        case .monospaced: .monospaced
        case .serif: .serif
        case .rounded: .rounded
        default: .default
        }
        guard design != .default,
              let descriptor = base.fontDescriptor.withDesign(design),
              let font = NSFont(descriptor: descriptor, size: size) else { return base }
        return font
    }

    func railTone(for period: DayTimeRail.Period) -> Color {
        switch period {
        case .night: railNight
        case .morning: railMorning
        case .afternoon: railAfternoon
        case .evening: railEvening
        }
    }

    static let film = makeFilm()
    static let brutal = makeBrutal()

    static func style(_ style: VisualStyle?) -> Theme {
        style == .brutal ? brutal : film
    }

    static let titleSize: CGFloat = 21
    static let titleYearSize: CGFloat = 13.5
    static let dayNumberSize: CGFloat = 13.5
    static let todayNumberSize: CGFloat = 12
    static let labelSize: CGFloat = 11.5
    static let smallSize: CGFloat = 9.5
    static let planTextSize: CGFloat = 12

    static let dayHeaderSize: CGFloat = 18
    static let dayTextSize: CGFloat = 13
    static let daySmallSize: CGFloat = 11

    static let outerPaddingH: CGFloat = 16
    static let outerPaddingV: CGFloat = 12
    static let sectionSpacing: CGFloat = 7
    static let cellPaddingH: CGFloat = 7
    static let titleBarHeight: CGFloat = 24
    static let planHeight: CGFloat = 150
    static let planRowHeight: CGFloat = 20
    static let planRowSpacing: CGFloat = 2.5
    static let planPaddingH: CGFloat = 12
    static let planPaddingV: CGFloat = 7
    static let planTitleGap: CGFloat = 5
    static let heatBarWidth: CGFloat = 9
    static let heatBarHeight: CGFloat = 9
    static let heatBarSpacing: CGFloat = 3
    static let habitHeatWidth: CGFloat = heatBarWidth * 7 + heatBarSpacing * 6
    static let habitCellInset: CGFloat = 8
    static let habitHoverInset: CGFloat = 3
    static let todayCircleSize: CGFloat = 20
    static let planCircleSize: CGFloat = 10
    static let circleInset: CGFloat = 3

    static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(.sRGB, red: r, green: g, blue: b)
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.film
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

private struct TileStyleModifier: ViewModifier {
    @Environment(\.theme) private var theme
    let fill: KeyPath<Theme, Color>
    let active: Bool
    let done: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.tileRadius, style: .continuous)
        let stroke = active ? theme.accent : (done ? theme.done.opacity(0.48) : theme.tileBorder)
        return content
            .background {
                shape.fill(theme[keyPath: fill]).themeShadow(theme)
            }
            .overlay(shape.strokeBorder(stroke, lineWidth: active ? theme.activeBorderWidth : theme.borderWidth))
            .animation(.easeOut(duration: 0.18), value: active)
            .animation(.easeOut(duration: 0.24), value: done)
    }
}

extension View {
    func themeShadow(_ theme: Theme) -> some View {
        shadow(color: theme.tileShadow, radius: theme.shadowRadius, x: theme.shadowOffset.width, y: theme.shadowOffset.height)
    }

    func tileStyle(_ fill: KeyPath<Theme, Color> = \.tile, active: Bool = false, done: Bool = false) -> some View {
        modifier(TileStyleModifier(fill: fill, active: active, done: done))
    }
}

struct Hairline: View {
    @Environment(\.theme) private var theme
    var vertical = false
    var tint: Color? = nil

    var body: some View {
        Rectangle().fill(tint ?? theme.divider).frame(width: vertical ? 0.5 : nil, height: vertical ? nil : 0.5)
    }
}

struct CardHeader<Trailing: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    var done = false
    var editing = false
    @ViewBuilder let trailing: () -> Trailing

    init(_ title: String, done: Bool = false, editing: Bool = false,
         @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.title = title
        self.done = done
        self.editing = editing
        self.trailing = trailing
    }

    var body: some View {
        let lineTint = editing ? theme.accent.opacity(0.45) : (done ? theme.done.opacity(0.42) : nil)
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 4) {
                Text(title).font(.system(size: Theme.labelSize, weight: .semibold, design: Theme.monoDesign))
                    .tracking(theme.labelTracking).foregroundStyle(theme.labelText).lineLimit(1)
                trailing()
                if done && !editing {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(theme.done)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                        .help("全部达成")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: done)
            .animation(.easeOut(duration: 0.15), value: editing)
            Hairline(tint: lineTint)
        }
    }
}
