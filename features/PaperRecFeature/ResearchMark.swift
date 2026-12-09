import SwiftUI

public struct ResearchMark: View {
    public init() {}

    private static let page = Color(red: 1.0, green: 0.985, blue: 0.95)
    private static let ink = Color(red: 0.36, green: 0.38, blue: 0.42)
    private static let glass = Color(red: 0.90, green: 0.95, blue: 0.97)
    private static let liquid = Color(red: 0.22, green: 0.58, blue: 0.56)
    private static let rim = Color(red: 0.30, green: 0.40, blue: 0.46)

    public var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 64, y: size.height / 48)
            context.fill(Path(ellipseIn: CGRect(x: 8, y: 41, width: 48, height: 5)), with: .color(.black.opacity(0.08)))
            var back = context
            back.translateBy(x: 24, y: 24); back.rotate(by: .degrees(-9)); back.translateBy(x: -24, y: -24)
            let sheet = CGRect(x: 8, y: 6, width: 28, height: 34)
            back.fill(Path(roundedRect: sheet, cornerRadius: 2), with: .color(Self.page))
            back.stroke(Path(roundedRect: sheet, cornerRadius: 2), with: .color(.black.opacity(0.12)), lineWidth: 0.6)
            for (i, width) in [20.0, 17, 20, 12].enumerated() {
                back.fill(Path(roundedRect: CGRect(x: sheet.minX + 4, y: sheet.minY + 6 + CGFloat(i) * 5, width: width, height: 1.2), cornerRadius: 0.6),
                          with: .color(Self.ink.opacity(0.35)))
            }
            let flask = Self.flask()
            context.fill(flask, with: .color(Self.glass))
            var liquid = context
            liquid.clip(to: flask)
            liquid.fill(Path(CGRect(x: 20, y: 27, width: 40, height: 16)), with: .color(Self.liquid.opacity(0.85)))
            liquid.fill(Path(CGRect(x: 20, y: 27, width: 40, height: 1.4)), with: .color(.white.opacity(0.35)))
            for bubble in [CGRect(x: 37, y: 31, width: 2.6, height: 2.6), CGRect(x: 42, y: 34.5, width: 1.8, height: 1.8), CGRect(x: 34, y: 36, width: 1.5, height: 1.5)] {
                liquid.fill(Path(ellipseIn: bubble), with: .color(.white.opacity(0.55)))
            }
            context.stroke(flask, with: .color(Self.rim), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
            context.fill(Path(roundedRect: CGRect(x: 33, y: 4.5, width: 10, height: 2.4), cornerRadius: 1.2), with: .color(Self.rim))
            context.fill(Path(roundedRect: CGRect(x: 25.5, y: 22, width: 1.4, height: 14), cornerRadius: 0.7), with: .color(.white.opacity(0.6)))
        }
    }

    private static func flask() -> Path {
        Path { p in
            p.move(to: CGPoint(x: 34.5, y: 6))
            p.addLine(to: CGPoint(x: 34.5, y: 18))
            p.addLine(to: CGPoint(x: 23, y: 37))
            p.addQuadCurve(to: CGPoint(x: 26, y: 41), control: CGPoint(x: 21.5, y: 41))
            p.addLine(to: CGPoint(x: 50, y: 41))
            p.addQuadCurve(to: CGPoint(x: 53, y: 37), control: CGPoint(x: 54.5, y: 41))
            p.addLine(to: CGPoint(x: 41.5, y: 18))
            p.addLine(to: CGPoint(x: 41.5, y: 6))
            p.closeSubpath()
        }
    }
}
