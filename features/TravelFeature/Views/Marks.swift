import SwiftUI

struct NumberBadge: View {
    var number: Int
    var color: Color = .accentColor
    var highlighted = false
    var dimmed = false
    var size: CGFloat = 24

    var body: some View {
        Text("\(number)").font(.system(size: size * (number > 9 ? 0.42 : 0.5), weight: .bold, design: .rounded)).monospacedDigit()
            .foregroundStyle(.white).frame(width: size, height: size)
            .background(Circle().fill(highlighted ? Color.orange : color))
            .overlay(Circle().strokeBorder(.white, lineWidth: size > 24 ? 2.5 : 1.5))
            .shadow(color: .black.opacity(0.25), radius: highlighted ? 4 : 1.5, y: 1).opacity(dimmed ? 0.55 : 1)
    }
}

extension Color {
    static func stop(_ index: Int) -> Color {
        let c = StopPalette.color(index)
        return Color(.sRGB, red: c.red, green: c.green, blue: c.blue)
    }
}

extension TransportMode {
    var tint: Color {
        switch self {
        case .train: .indigo
        case .flight: .teal
        case .bus: .green
        case .car: .brown
        case .walk: .pink
        case .bike: .mint
        }
    }
}

struct PlaceDot: View, Equatable {
    var inTrip: Bool
    var highlighted = false
    var size: CGFloat = 24

    var body: some View {
        let filled = inTrip || highlighted
        let tint: Color = highlighted ? .orange : inTrip ? .accentColor : .gray
        Image(systemName: inTrip ? "suitcase.fill" : "mappin").font(.system(size: size * 0.45, weight: .bold))
            .foregroundStyle(filled ? Color.white : tint).frame(width: size, height: size)
            .background(Circle().fill(filled ? tint : Color.white))
            .overlay(Circle().strokeBorder(filled ? Color.white : tint, lineWidth: size > 22 ? 2 : 1.5))
            .shadow(color: .black.opacity(0.25), radius: highlighted ? 4 : 1.5, y: 1)
    }
}

struct SegmentModeDot: View {
    var mode: TransportMode?
    var highlighted = false
    var size: CGFloat = 20

    var body: some View {
        let tint = highlighted ? Color.orange : mode?.tint ?? Color.gray
        Image(systemName: mode?.symbolName ?? "questionmark").font(.system(size: size * 0.5, weight: .bold))
            .foregroundStyle(mode == nil && !highlighted ? tint : .white).frame(width: size, height: size)
            .background(Circle().fill(mode == nil && !highlighted ? Color.white : tint))
            .overlay(Circle().strokeBorder(mode == nil && !highlighted ? tint.opacity(0.7) : .white, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
    }
}
