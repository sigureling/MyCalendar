import AppKit
import SwiftUI
import FeatureKit

struct BookTheme: Equatable {
    let brutal: Bool

    var desk: NSColor {
        brutal
            ? NSColor(srgbRed: 0.780, green: 0.774, blue: 0.752, alpha: 1)
            : NSColor(srgbRed: 0.800, green: 0.705, blue: 0.565, alpha: 1)
    }
    var deskGlow: NSColor {
        NSColor(srgbRed: 0.945, green: 0.890, blue: 0.775, alpha: 1)
    }
    var paperTint: NSColor {
        brutal
            ? NSColor(srgbRed: 0.962, green: 0.956, blue: 0.938, alpha: 1)
            : NSColor(srgbRed: 0.961, green: 0.949, blue: 0.910, alpha: 1)
    }
    var pageEdge: NSColor {
        brutal
            ? NSColor(srgbRed: 0.855, green: 0.848, blue: 0.825, alpha: 1)
            : NSColor(srgbRed: 0.918, green: 0.880, blue: 0.796, alpha: 1)
    }
    var pageLine: NSColor {
        brutal
            ? NSColor(srgbRed: 0.12, green: 0.12, blue: 0.11, alpha: 0.32)
            : NSColor(srgbRed: 0.45, green: 0.35, blue: 0.24, alpha: 0.24)
    }
    var shadow: NSColor {
        brutal
            ? NSColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1)
            : NSColor(srgbRed: 0.24, green: 0.15, blue: 0.07, alpha: 1)
    }
    var ribbon: NSColor {
        brutal
            ? NSColor(srgbRed: 0.784, green: 0.125, blue: 0.094, alpha: 1)
            : NSColor(srgbRed: 0.788, green: 0.306, blue: 0.231, alpha: 1)
    }
    var wall: Color {
        brutal
            ? Color(red: 0.937, green: 0.925, blue: 0.894)
            : Color(red: 0.961, green: 0.949, blue: 0.910)
    }
    var ink: Color {
        brutal
            ? Color(red: 0.102, green: 0.100, blue: 0.098)
            : Color(red: 0.180, green: 0.149, blue: 0.125)
    }
    var faint: Color { ink.opacity(brutal ? 0.56 : 0.48) }
    var accent: Color { Color(nsColor: ribbon) }
    var shelf: Color {
        brutal
            ? Color(red: 0.765, green: 0.758, blue: 0.735)
            : Color(red: 0.52, green: 0.35, blue: 0.23)
    }
    var shelfEdge: Color {
        brutal
            ? Color(red: 0.615, green: 0.608, blue: 0.588)
            : Color(red: 0.38, green: 0.24, blue: 0.16)
    }

    var titleDesign: Font.Design { brutal ? .monospaced : .serif }
    var bodyDesign: Font.Design { brutal ? .monospaced : .rounded }
    var titleWeight: Font.Weight { brutal ? .bold : .semibold }
    var cornerRadius: CGFloat { brutal ? 0 : 5 }
    var spineRadius: CGFloat { brutal ? 0 : 2 }
    var shelfRadius: CGFloat { brutal ? 0 : 3 }
    var borderWidth: CGFloat { brutal ? 1.5 : 0.8 }
    var borderColor: Color { brutal ? ink.opacity(0.84) : .black.opacity(0.14) }

    var reader: ReaderStyle { ReaderStyle(ink: ink, accent: accent, paper: paperTint, wall: wall, isDark: false, brutal: brutal) }

    private static let covers: [Color] = [
        Color(red: 0.30, green: 0.45, blue: 0.66), Color(red: 0.20, green: 0.50, blue: 0.45), Color(red: 0.66, green: 0.42, blue: 0.20),
        Color(red: 0.55, green: 0.32, blue: 0.50), Color(red: 0.40, green: 0.50, blue: 0.25), Color(red: 0.66, green: 0.31, blue: 0.30)]

    static func coverColor(_ title: String) -> Color {
        covers[title.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % covers.count]
    }
}
