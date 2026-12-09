import SwiftUI

public struct BookMark: View {
    public init() {}

    private static let cover = Color(red: 0.62, green: 0.30, blue: 0.24)
    private static let page = Color(red: 1.0, green: 0.98, blue: 0.93)
    private static let edge = Color(red: 0.90, green: 0.86, blue: 0.78)
    private static let ink = Color(red: 0.45, green: 0.40, blue: 0.34)
    private static let ribbon = Color(red: 0.30, green: 0.45, blue: 0.66)

    public var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 64, y: size.height / 48)
            context.fill(Path(ellipseIn: CGRect(x: 8, y: 41, width: 48, height: 5)), with: .color(.black.opacity(0.08)))
            context.fill(spread(top: 9, bottom: 41, sag: 3, inset: 0), with: .color(Self.cover))
            context.fill(spread(top: 8, bottom: 38.5, sag: 2.6, inset: 3), with: .color(Self.edge))
            for side in [-1.0, 1.0] {
                let page = leaf(side: side)
                context.fill(page, with: .color(Self.page))
                context.stroke(page, with: .color(.black.opacity(0.12)), lineWidth: 0.6)
                for row in 0..<5 {
                    let y = 13 + CGFloat(row) * 4.2
                    let width: CGFloat = row == 4 ? 11 : 17
                    let x = side < 0 ? 12.5 : 35.5
                    context.fill(Path(roundedRect: CGRect(x: x, y: y, width: width, height: 1.1), cornerRadius: 0.55),
                                 with: .color(Self.ink.opacity(0.35)))
                }
            }
            context.fill(Path(CGRect(x: 31.2, y: 6, width: 1.6, height: 30)), with: .color(.black.opacity(0.10)))
            var ribbon = Path()
            ribbon.move(to: CGPoint(x: 38, y: 5.5))
            ribbon.addLine(to: CGPoint(x: 41, y: 5.5))
            ribbon.addLine(to: CGPoint(x: 41, y: 17))
            ribbon.addLine(to: CGPoint(x: 39.5, y: 15.4))
            ribbon.addLine(to: CGPoint(x: 38, y: 17))
            ribbon.closeSubpath()
            context.fill(ribbon, with: .color(Self.ribbon))
        }
    }

    private func leaf(side: CGFloat) -> Path {
        let outer: CGFloat = 32 + side * 24
        return Path { p in
            p.move(to: CGPoint(x: 32, y: 7))
            p.addQuadCurve(to: CGPoint(x: outer, y: 6), control: CGPoint(x: 32 + side * 12, y: 3.5))
            p.addLine(to: CGPoint(x: outer, y: 36))
            p.addQuadCurve(to: CGPoint(x: 32, y: 37), control: CGPoint(x: 32 + side * 12, y: 33.5))
            p.closeSubpath()
        }
    }

    private func spread(top: CGFloat, bottom: CGFloat, sag: CGFloat, inset: CGFloat) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 5 + inset, y: top))
            p.addLine(to: CGPoint(x: 5 + inset, y: bottom - sag))
            p.addQuadCurve(to: CGPoint(x: 32, y: bottom), control: CGPoint(x: 18, y: bottom - sag))
            p.addQuadCurve(to: CGPoint(x: 59 - inset, y: bottom - sag), control: CGPoint(x: 46, y: bottom - sag))
            p.addLine(to: CGPoint(x: 59 - inset, y: top))
            p.closeSubpath()
        }
    }
}
