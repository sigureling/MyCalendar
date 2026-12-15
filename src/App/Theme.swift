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
    let card: Color
    let tile: Color
    let outMonthTile: Color
    let planTile: Color
    let text: Color
    let secondaryText: Color
    let accent: Color
    let weekend: Color
    let done: Color
    let highlight: Color
    let railNight: Color
    let railMorning: Color
    let railAfternoon: Color
    let railEvening: Color
    let titleDesign: Font.Design
    let bodyDesign: Font.Design

    var isDark: Bool { style == .night }
    var sharp: Bool { style == .brutal }
    var titleWeight: Font.Weight { sharp ? .black : .bold }
    var windowRadius: CGFloat { sharp ? 2 : 8 }
    var tileRadius: CGFloat { sharp ? 0 : 5 }
    var badgeRadius: CGFloat { corner(3) }
    func corner(_ value: CGFloat) -> CGFloat { sharp ? 0 : value }
    var windowBorderWidth: CGFloat { sharp ? 1.5 : 1 }
    var borderWidth: CGFloat { sharp ? 1 : 0.65 }
    var activeBorderWidth: CGFloat { sharp ? 1.8 : 1.25 }
    var windowBorder: Color { text.opacity(sharp ? 0.92 : 0.32) }
    var tileBorder: Color { text.opacity(sharp ? 0.74 : 0.18) }
    var outMonthBorder: Color { text.opacity(sharp ? 0.28 : 0.10) }
    var tileShadow: Color { sharp ? text.opacity(0.48) : .black.opacity(isDark ? 0.22 : 0.08) }
    var shadowRadius: CGFloat { sharp ? 0 : 1.5 }
    var shadowOffset: CGSize { sharp ? CGSize(width: 2, height: 2) : CGSize(width: 0, height: 1) }
    var outMonthOpacity: Double { isDark ? 0.70 : 0.64 }

    static let checkCornerRatio: CGFloat = 0.22
    static let todayBorderWidth: CGFloat = 1.5
    static let monoDesign: Font.Design = .monospaced
    var nsText: NSColor { NSColor(text) }
    var divider: Color { text.opacity(sharp ? 0.25 : 0.16) }
    var restTint: Color { weekend.opacity(isDark ? 0.07 : 0.045) }
    var todayFill: Color { highlight.opacity(isDark ? 0.17 : 0.26) }
    var hover: Color { highlight.opacity(0.15) }
    var controlFill: Color { text.opacity(0.07) }
    var labelText: Color { text.opacity(0.84) }
    var doneText: Color { secondaryText.opacity(0.85) }
    var timeText: Color { text.opacity(0.80) }
    var faint: Color { text.opacity(sharp ? 0.18 : 0.13) }
    var onAccent: Color { tile }
    var popoverBackground: Color { card }

    var sunFlat: Color { railMorning }
    var cloudFlat: Color { Self.rgb(0xD1D6D6) }
    var cloudOvercast: Color { Self.rgb(0xA8B3B8) }
    var cloudStorm: Color { Self.rgb(0x6B7A85) }
    var fogBand: Color { secondaryText.opacity(0.64) }
    var rainDrop: Color { railNight }
    var snowFlake: Color { Self.rgb(0xA6CCE0) }
    var blush: Color { weekend.opacity(0.28) }
    var sunrise: SunTone {
        SunTone(disc: Gradient(colors: [Self.rgb(0xFFDE87), sunFlat]), ray: sunFlat,
                water: sunFlat.opacity(0.64), glow: sunFlat.opacity(0.32), ink: labelText)
    }
    var sunset: SunTone {
        SunTone(disc: Gradient(colors: [sunFlat, railAfternoon]), ray: railAfternoon,
                water: railAfternoon.opacity(0.55), glow: railAfternoon.opacity(0.26), ink: labelText)
    }

    var railTone: Color { sharp ? railNight : accent }
    var headerChip: Color { todayFill }
    var railBlock: Color { tile }
    var railBorder: Color { text.opacity(sharp ? 0.72 : 0.32) }
    var railDoneBorder: Color { done.opacity(0.48) }
    var dockRing: Color { railBorder }
    var tickHour: Color { text.opacity(0.09) }
    var tickMajorHour: Color { text.opacity(sharp ? 0.30 : 0.23) }

    var cozyWall: LinearGradient { LinearGradient(colors: [planTile, outMonthTile], startPoint: .top, endPoint: .bottom) }
    var cozyNight: Gradient { Gradient(colors: [Self.rgb(0x242E3D), Self.rgb(0x54637A)]) }
    var cozyFrame: Color { text.opacity(sharp ? 1 : 0.8) }
    var cozySill: Color { secondaryText }
    var cozyMoon: Color { Self.rgb(0xFAE8B3) }
    var cozyDay: Gradient { Gradient(colors: [Self.rgb(0x94C2D6), Self.rgb(0xE0EBE3)]) }
    var cozyRain: Color { Self.rgb(0xA8CCDB) }
    var cozySteam: Color { .white.opacity(0.86) }
    var cozyPot: Color { weekend }
    var cozyShadow: Color { tileShadow }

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

    static func style(_ style: VisualStyle?) -> Theme {
        switch style ?? .standard {
        case .film: .film
        case .brutal: .brutal
        case .pine: .pine
        case .night: .night
        }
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

    static func rgb(_ hex: UInt32) -> Color {
        func channel(_ shift: Int) -> Double { Double(hex >> shift & 0xFF) / 255 }
        return Color(.sRGB, red: channel(16), green: channel(8), blue: channel(0))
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
                    .foregroundStyle(theme.labelText).lineLimit(1)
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
