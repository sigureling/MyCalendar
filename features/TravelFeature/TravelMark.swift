import SwiftUI

public struct TravelMark: View {
    public init() {}

    private static let seas = [Color(red: 0.55, green: 0.76, blue: 0.96), Color(red: 0.42, green: 0.66, blue: 0.92),
                               Color(red: 0.55, green: 0.76, blue: 0.96)]
    private static let land = Color(red: 0.96, green: 0.98, blue: 1.0)
    private static let route = Color(red: 0.98, green: 0.53, blue: 0.13)
    private static let pin = Color(red: 0.86, green: 0.27, blue: 0.22)

    public var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 64, y: size.height / 48)
            context.fill(Path(ellipseIn: CGRect(x: 8, y: 41, width: 48, height: 5)), with: .color(.black.opacity(0.08)))
            let xs: [CGFloat] = [10, 25, 39, 54]
            let tops: [CGFloat] = [8, 5, 8, 5]
            let panels = (0..<3).map { i in
                Path { p in
                    p.move(to: CGPoint(x: xs[i], y: tops[i]))
                    p.addLine(to: CGPoint(x: xs[i + 1], y: tops[i + 1]))
                    p.addLine(to: CGPoint(x: xs[i + 1], y: tops[i + 1] + 31))
                    p.addLine(to: CGPoint(x: xs[i], y: tops[i] + 31))
                    p.closeSubpath()
                }
            }
            var sheet = Path()
            for (i, panel) in panels.enumerated() {
                context.fill(panel, with: .color(Self.seas[i]))
                sheet.addPath(panel)
            }
            var map = context
            map.clip(to: sheet)
            var land = Path()
            land.move(to: CGPoint(x: 33, y: 0))
            land.addCurve(to: CGPoint(x: 30, y: 21), control1: CGPoint(x: 36, y: 8), control2: CGPoint(x: 28, y: 14))
            land.addCurve(to: CGPoint(x: 41, y: 31), control1: CGPoint(x: 32, y: 27), control2: CGPoint(x: 37, y: 26))
            land.addCurve(to: CGPoint(x: 47, y: 42), control1: CGPoint(x: 44, y: 35), control2: CGPoint(x: 43, y: 40))
            land.addLine(to: CGPoint(x: 60, y: 42))
            land.addLine(to: CGPoint(x: 60, y: 0))
            land.closeSubpath()
            land.addEllipse(in: CGRect(x: 13, y: 12, width: 8, height: 13))
            map.fill(land, with: .color(Self.land))
            var fold = context
            fold.clip(to: panels[1])
            fold.fill(panels[1], with: .color(.black.opacity(0.06)))
            panels.forEach { context.stroke($0, with: .color(.black.opacity(0.12)), lineWidth: 0.6) }
            var route = Path()
            route.move(to: CGPoint(x: 17, y: 30))
            route.addCurve(to: CGPoint(x: 31, y: 20), control1: CGPoint(x: 21, y: 22), control2: CGPoint(x: 26, y: 27))
            route.addCurve(to: CGPoint(x: 47, y: 27), control1: CGPoint(x: 36, y: 13), control2: CGPoint(x: 43, y: 21))
            context.stroke(route, with: .color(Self.route), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3.2, 2.6]))
            context.fill(Path(ellipseIn: CGRect(x: 14.5, y: 27.5, width: 5, height: 5)), with: .color(.white))
            context.stroke(Path(ellipseIn: CGRect(x: 14.5, y: 27.5, width: 5, height: 5)), with: .color(Self.route), lineWidth: 1.4)
            var pin = Path()
            pin.addArc(center: CGPoint(x: 47, y: 20), radius: 5, startAngle: .degrees(150), endAngle: .degrees(30), clockwise: false)
            pin.addLine(to: CGPoint(x: 47, y: 29))
            pin.closeSubpath()
            context.fill(pin, with: .color(Self.pin))
            context.fill(Path(ellipseIn: CGRect(x: 45, y: 18, width: 4, height: 4)), with: .color(.white))
        }
    }
}
