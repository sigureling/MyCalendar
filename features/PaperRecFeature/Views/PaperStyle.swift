import SwiftUI
import AppKit
import FeatureKit

public struct PaperTheme: Equatable, Sendable {
    public let isDark: Bool
    public let paperColor: NSColor
    public let cardColor: NSColor
    public let shelfColor: NSColor
    public let inkColor: NSColor
    public let accentColor: NSColor
    public let sealColor: NSColor

    public let radius: CGFloat
    public let cardRadius: CGFloat
    public let borderWidth: CGFloat
    public let shadowOpacity: Double
    public let shadowRadius: CGFloat
    public let shadowOffset: CGSize

    public init(isDark: Bool, paperColor: NSColor, cardColor: NSColor, shelfColor: NSColor, inkColor: NSColor,
                accentColor: NSColor, sealColor: NSColor, radius: CGFloat, cardRadius: CGFloat, borderWidth: CGFloat,
                shadowOpacity: Double, shadowRadius: CGFloat, shadowOffset: CGSize) {
        self.isDark = isDark; self.paperColor = paperColor; self.cardColor = cardColor; self.shelfColor = shelfColor
        self.inkColor = inkColor; self.accentColor = accentColor; self.sealColor = sealColor
        self.radius = radius; self.cardRadius = cardRadius; self.borderWidth = borderWidth
        self.shadowOpacity = shadowOpacity; self.shadowRadius = shadowRadius; self.shadowOffset = shadowOffset
    }

    var isBrutal: Bool { radius == 0 && borderWidth > 1 }
    var smallRadius: CGFloat { radius == 0 ? 0 : min(radius, 5) }

    public var accent: Color { Color(nsColor: accentColor) }
    public var ink: Color { Color(nsColor: inkColor) }
    var reader: ReaderStyle { ReaderStyle(ink: ink, accent: accent, paper: cardColor, wall: canvas, isDark: isDark, brutal: isBrutal) }
    var secondaryInk: Color { ink.opacity(0.60) }
    var faintInk: Color { ink.opacity(0.36) }
    public var canvas: Color { Color(nsColor: paperColor) }
    var surface: Color { Color(nsColor: cardColor) }
    public var shelf: Color { Color(nsColor: shelfColor) }
    var line: Color { ink.opacity(isBrutal ? 0.72 : (isDark ? 0.14 : 0.11)) }
    var subtleLine: Color { ink.opacity(isBrutal ? 0.24 : (isDark ? 0.08 : 0.07)) }
    var wash: Color { accent.opacity(isDark ? 0.22 : 0.11) }
    var hoverWash: Color { ink.opacity(isDark ? 0.08 : 0.05) }
    var shadow: Color { Color.black.opacity(shadowOpacity) }

    private var titleDesign: Font.Design { isBrutal ? .monospaced : .serif }
    var sheetTitleFont: Font { .system(size: 17, weight: isBrutal ? .heavy : .semibold, design: titleDesign) }
    var titleFont: Font { .system(size: isBrutal ? 20 : 22, weight: isBrutal ? .heavy : .semibold, design: titleDesign) }
    var paperTitleFont: Font { .system(size: isBrutal ? 15 : 15.5, weight: .semibold, design: isBrutal ? .default : .serif) }
    var headingFont: Font { .system(size: 11, weight: .semibold, design: isBrutal ? .monospaced : .default) }
    var bodyFont: Font { .system(size: 13) }
    var captionFont: Font { .system(size: 12) }
    var monoCaptionFont: Font { .system(size: 11, weight: .medium, design: .monospaced).monospacedDigit() }

    public static let fallback = PaperTheme(isDark: false, paperColor: tone(light: (0.965, 0.945, 0.905), dark: (0.110, 0.098, 0.086)),
        cardColor: tone(light: (0.995, 0.988, 0.968), dark: (0.152, 0.137, 0.119)),
        shelfColor: tone(light: (0.925, 0.898, 0.848), dark: (0.084, 0.075, 0.066)),
        inkColor: tone(light: (0.165, 0.141, 0.114), dark: (0.925, 0.894, 0.840)),
        accentColor: tone(light: (0.161, 0.357, 0.380), dark: (0.478, 0.706, 0.718)),
        sealColor: tone(light: (0.702, 0.239, 0.173), dark: (0.851, 0.420, 0.341)),
        radius: 6, cardRadius: 8, borderWidth: 1, shadowOpacity: 0.08, shadowRadius: 4, shadowOffset: CGSize(width: 0, height: 1)
    )

    public static func fixed(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
    }

    private static func tone(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> NSColor {
        NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        }
    }
}

private struct PaperThemeKey: EnvironmentKey {
    static let defaultValue = PaperTheme.fallback
}

extension EnvironmentValues {
    public var paperTheme: PaperTheme { get { self[PaperThemeKey.self] } set { self[PaperThemeKey.self] = newValue } }
}

enum PaperStyle {
    static let palette: [Color] = [Color(red: 0.30, green: 0.45, blue: 0.66), Color(red: 0.20, green: 0.56, blue: 0.50), Color(red: 0.72, green: 0.48, blue: 0.20),
        Color(red: 0.62, green: 0.36, blue: 0.56), Color(red: 0.44, green: 0.56, blue: 0.27), Color(red: 0.74, green: 0.37, blue: 0.36)]
    static func branch(_ path: String) -> Color { palette[Naming.tint(path, slots: palette.count)] }

    static let s1: CGFloat = 4, s2: CGFloat = 8, s3: CGFloat = 12, s4: CGFloat = 16, s6: CGFloat = 24
    static let titlebar: CGFloat = 40
    static let lights: CGFloat = 78
}

struct PaneHeader<Actions: View>: View {
    @Environment(\.paperTheme) private var theme
    let title: String
    var subtitle = ""
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        HStack(alignment: .center, spacing: PaperStyle.s3) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(theme.titleFont).foregroundStyle(theme.ink).lineLimit(1)
                if !subtitle.isEmpty {
                    Text(subtitle).font(theme.captionFont).foregroundStyle(theme.secondaryInk).lineLimit(1).truncationMode(.middle)
                }
            }
            Spacer(minLength: PaperStyle.s4)
            HStack(spacing: 6) {
                actions()
            }
        }
        .padding(.horizontal, PaperStyle.s6).padding(.vertical, 16)
        .background(theme.canvas)
        .overlay(alignment: .bottom) { Rectangle().fill(theme.line).frame(height: theme.borderWidth) }
        .zIndex(2)
    }
}

struct PaperButtonStyle: ButtonStyle {
    @Environment(\.paperTheme) private var theme
    @Environment(\.isEnabled) private var enabled
    var prominent = false
    var compact = false
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.smallRadius, style: .continuous)
        let bg: Color = if prominent {
            theme.accent.opacity(configuration.isPressed ? 0.85 : (hovered ? 0.92 : 1))
        } else if configuration.isPressed {
            theme.hoverWash
        } else {
            theme.surface.opacity(hovered ? 1 : 0.85)
        }
        let border: Color = prominent ? theme.accent : (hovered ? theme.ink.opacity(0.32) : theme.line)
        configuration.label
            .font(compact ? theme.captionFont.weight(.medium) : theme.bodyFont.weight(.medium))
            .foregroundStyle(prominent ? theme.surface : theme.ink)
            .padding(.horizontal, compact ? 9 : 11)
            .padding(.vertical, compact ? 4 : 5.5)
            .background(bg, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: theme.borderWidth))
            .opacity(enabled ? 1 : 0.45)
            .contentShape(shape)
            .onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: hovered)
    }
}

struct PaperIconButton: View {
    @Environment(\.paperTheme) private var theme
    let symbol: String
    let help: String
    var label: String? = nil
    var destructive = false
    var size: CGFloat = 26
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.smallRadius, style: .continuous)
        let framed = label != nil
        let fg: Color = hovered ? (destructive ? theme.accent : theme.ink) : (framed ? theme.ink.opacity(0.78) : theme.secondaryInk)
        let bg: Color = if framed {
            hovered ? (destructive ? theme.wash : theme.surface) : theme.surface.opacity(0.68)
        } else {
            hovered ? (destructive ? theme.wash : theme.hoverWash) : .clear
        }
        let border: Color = if framed {
            hovered ? (destructive ? theme.accent.opacity(0.55) : theme.ink.opacity(0.32)) : theme.line
        } else {
            hovered && theme.isBrutal ? theme.line : .clear
        }
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: framed ? 13.5 : 12, weight: .medium))
                .foregroundStyle(fg)
                .frame(width: size, height: size)
                .background(bg, in: shape)
                .overlay(shape.strokeBorder(border, lineWidth: theme.borderWidth))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .overlay(alignment: .top) {
            if hovered, let label {
                Text(label)
                    .font(theme.captionFont.weight(.medium))
                    .foregroundStyle(destructive ? theme.accent : theme.ink)
                    .fixedSize()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(theme.surface, in: shape)
                    .overlay(shape.strokeBorder(destructive ? theme.accent.opacity(0.45) : theme.line, lineWidth: theme.borderWidth))
                    .shadow(color: theme.shadow, radius: theme.isBrutal ? 0 : 4, x: theme.isBrutal ? 2 : 0, y: 2)
                    .offset(y: size + 6)
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .offset(y: -2)))
            }
        }
        .zIndex(hovered ? 10 : 0)
        .animation(.easeOut(duration: 0.12), value: hovered)
        .accessibilityLabel(help)
        .help(framed ? "" : help)
    }
}

struct PaperErrorStrip: View {
    @Environment(\.paperTheme) private var theme
    let message: String
    var retry: (() -> Void)?
    var dismiss: (() -> Void)?

    var body: some View {
        HStack(spacing: PaperStyle.s2) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(message).font(theme.captionFont).foregroundStyle(theme.ink).textSelection(.enabled).lineLimit(2)
            Spacer()
            if let retry { Button("重试", action: retry).buttonStyle(PaperButtonStyle(compact: true)) }
            if let dismiss {
                PaperIconButton(symbol: "xmark", help: "关闭", size: 22, action: dismiss)
            }
        }
        .padding(.horizontal, PaperStyle.s6).padding(.vertical, PaperStyle.s2).background(Color.orange.opacity(0.10))
        .overlay(alignment: .bottom) { Rectangle().fill(theme.line).frame(height: theme.borderWidth) }
    }
}

extension View {
    func panel(_ theme: PaperTheme) -> some View {
        background(theme.surface, in: RoundedRectangle(cornerRadius: theme.radius))
            .overlay(RoundedRectangle(cornerRadius: theme.radius).stroke(theme.line, lineWidth: theme.borderWidth))
    }
}

struct BranchDot: View {
    let path: String
    var body: some View { Circle().fill(PaperStyle.branch(path)).frame(width: 7, height: 7) }
}

struct Count: View {
    @Environment(\.paperTheme) private var theme
    let value: Int
    var body: some View {
        if value > 0 { Text(value.formatted()).font(theme.monoCaptionFont).foregroundStyle(theme.secondaryInk) }
    }
}
