import AppKit
import SwiftUI
import FeatureKit

struct BookTheme: Equatable {
    let reader: ReaderStyle
    var brutal: Bool { reader.brutal }
    var wall: Color { reader.wall }
    var ink: Color { reader.ink }
    var accent: Color { reader.accent }
    var shelf: Color { brutal ? wall : ink.opacity(0.42) }
    var shelfEdge: Color { ink.opacity(0.64) }
    var desk: NSColor { NSColor(wall).blended(withFraction: reader.isDark ? 0.12 : 0.22, of: .black) ?? NSColor(wall) }
    var deskGlow: NSColor { reader.paper }
    var paperTint: NSColor { reader.isDark ? .white : reader.paper }
    var pageEdge: NSColor { paperTint.blended(withFraction: 0.12, of: .black) ?? paperTint }
    var pageLine: NSColor { .black.withAlphaComponent(0.24) }
    var shadow: NSColor { .black }
    var ribbon: NSColor { NSColor(accent) }

    var titleDesign: Font.Design { brutal ? .monospaced : .serif }
    var bodyDesign: Font.Design { brutal ? .monospaced : .rounded }
    var titleWeight: Font.Weight { brutal ? .bold : .medium }
    var pageTitleFont: Font { .system(size: AppTypography.pageTitle, weight: titleWeight, design: titleDesign) }
    var sectionTitleFont: Font { .system(size: AppTypography.sectionTitle, weight: titleWeight, design: titleDesign) }
    var itemTitleFont: Font { .system(size: AppTypography.body, weight: brutal ? .bold : .medium, design: titleDesign) }
    var coverTitleFont: Font { .system(size: AppTypography.emphasis, weight: titleWeight, design: titleDesign) }
    var bodyFont: Font { .system(size: AppTypography.body, design: bodyDesign) }
    var labelFont: Font { .system(size: AppTypography.label, design: bodyDesign) }
    var monoLabelFont: Font { .system(size: AppTypography.label, weight: .medium, design: .monospaced) }
    var captionFont: Font { .system(size: AppTypography.caption, design: bodyDesign) }
    var monoCaptionFont: Font { .system(size: AppTypography.caption, design: .monospaced).monospacedDigit() }
    var cornerRadius: CGFloat { brutal ? 0 : 5 }
    var spineRadius: CGFloat { brutal ? 0 : 2 }
    var shelfRadius: CGFloat { brutal ? 0 : 3 }
    var borderWidth: CGFloat { brutal ? 1.5 : 0.8 }
    var borderColor: Color { brutal ? ink.opacity(0.84) : ink.opacity(0.18) }

    private static let covers: [Color] = [
        Color(red: 0.30, green: 0.45, blue: 0.66), Color(red: 0.20, green: 0.50, blue: 0.45), Color(red: 0.66, green: 0.42, blue: 0.20),
        Color(red: 0.55, green: 0.32, blue: 0.50), Color(red: 0.40, green: 0.50, blue: 0.25), Color(red: 0.66, green: 0.31, blue: 0.30)]

    static func coverColor(_ title: String) -> Color {
        covers[title.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % covers.count]
    }
}
