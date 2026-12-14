import AppKit
import SwiftUI
import FeatureKit

struct BookTheme: Equatable {
    let brutal: Bool

    var desk: NSColor { ns((0.780, 0.774, 0.752), (0.800, 0.705, 0.565)) }
    var deskGlow: NSColor { NSColor(srgbRed: 0.945, green: 0.890, blue: 0.775, alpha: 1) }
    var paperTint: NSColor { ns((0.962, 0.956, 0.938), (0.961, 0.949, 0.910)) }
    var pageEdge: NSColor { ns((0.855, 0.848, 0.825), (0.918, 0.880, 0.796)) }
    var pageLine: NSColor { ns((0.12, 0.12, 0.11), (0.45, 0.35, 0.24), alpha: brutal ? 0.32 : 0.24) }
    var shadow: NSColor { ns((0.08, 0.08, 0.08), (0.24, 0.15, 0.07)) }
    var ribbon: NSColor { ns((0.784, 0.125, 0.094), (0.788, 0.306, 0.231)) }
    var wall: Color { color((0.937, 0.925, 0.894), (0.961, 0.949, 0.910)) }
    var ink: Color { color((0.102, 0.100, 0.098), (0.180, 0.149, 0.125)) }
    var faint: Color { ink.opacity(brutal ? 0.56 : 0.48) }
    var accent: Color { Color(nsColor: ribbon) }
    var shelf: Color { color((0.765, 0.758, 0.735), (0.52, 0.35, 0.23)) }
    var shelfEdge: Color { color((0.615, 0.608, 0.588), (0.38, 0.24, 0.16)) }

    var titleDesign: Font.Design { brutal ? .monospaced : .serif }
    var bodyDesign: Font.Design { brutal ? .monospaced : .rounded }
    var titleWeight: Font.Weight { brutal ? .bold : .semibold }
    var cornerRadius: CGFloat { brutal ? 0 : 5 }
    var spineRadius: CGFloat { brutal ? 0 : 2 }
    var shelfRadius: CGFloat { brutal ? 0 : 3 }
    var borderWidth: CGFloat { brutal ? 1.5 : 0.8 }
    var borderColor: Color { brutal ? ink.opacity(0.84) : .black.opacity(0.14) }

    var reader: ReaderStyle { ReaderStyle(ink: ink, accent: accent, paper: paperTint, wall: wall, isDark: false, brutal: brutal) }

    private func ns(_ b: (CGFloat, CGFloat, CGFloat), _ f: (CGFloat, CGFloat, CGFloat), alpha: CGFloat = 1) -> NSColor {
        let v = brutal ? b : f
        return NSColor(srgbRed: v.0, green: v.1, blue: v.2, alpha: alpha)
    }

    private func color(_ b: (Double, Double, Double), _ f: (Double, Double, Double)) -> Color {
        let v = brutal ? b : f
        return Color(red: v.0, green: v.1, blue: v.2)
    }

    private static let covers: [Color] = [
        Color(red: 0.30, green: 0.45, blue: 0.66), Color(red: 0.20, green: 0.50, blue: 0.45), Color(red: 0.66, green: 0.42, blue: 0.20),
        Color(red: 0.55, green: 0.32, blue: 0.50), Color(red: 0.40, green: 0.50, blue: 0.25), Color(red: 0.66, green: 0.31, blue: 0.30)]

    static func coverColor(_ title: String) -> Color {
        covers[title.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % covers.count]
    }
}
