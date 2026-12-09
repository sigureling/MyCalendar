import SwiftUI

public struct AlbumMark: View {
    public init() {}

    private let safelight = Color(red: 0.80, green: 0.30, blue: 0.24)
    private let paper = Color(red: 0.96, green: 0.92, blue: 0.84)
    private let line = Color(red: 0.36, green: 0.28, blue: 0.24)

    public var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 64, y: size.height / 48)
            context.fill(Path(CGRect(x: 14, y: 0, width: 36, height: 24)),
                         with: .radialGradient(Gradient(colors: [safelight.opacity(0.40), safelight.opacity(0)]),
                                               center: CGPoint(x: 32, y: 5), startRadius: 0, endRadius: 16))
            context.stroke(Path { $0.move(to: CGPoint(x: 32, y: 0)); $0.addLine(to: CGPoint(x: 32, y: 2)) }, with: .color(line), lineWidth: 0.8)
            context.fill(Path { p in
                p.move(to: CGPoint(x: 29.5, y: 2)); p.addLine(to: CGPoint(x: 34.5, y: 2))
                p.addLine(to: CGPoint(x: 36.5, y: 5)); p.addLine(to: CGPoint(x: 27.5, y: 5)); p.closeSubpath()
            }, with: .color(line))
            context.fill(Path(ellipseIn: CGRect(x: 30, y: 4, width: 4, height: 3)), with: .color(safelight))
            var cord = Path()
            cord.move(to: CGPoint(x: 4, y: 11))
            cord.addQuadCurve(to: CGPoint(x: 60, y: 11), control: CGPoint(x: 32, y: 15))
            context.stroke(cord, with: .color(line), lineWidth: 0.9)
            print(in: context, at: CGPoint(x: 18, y: 13), angle: -4, developed: 1)
            print(in: context, at: CGPoint(x: 45, y: 13), angle: 5, developed: 0.45)
            context.fill(Path(ellipseIn: CGRect(x: 10, y: 43.5, width: 44, height: 3.5)), with: .color(.black.opacity(0.08)))
        }
    }

    private func print(in base: GraphicsContext, at top: CGPoint, angle: Double, developed: Double) {
        var context = base
        context.translateBy(x: top.x, y: top.y)
        context.rotate(by: .degrees(angle))
        let frame = CGRect(x: -11, y: 0, width: 22, height: 28)
        context.fill(Path(roundedRect: frame.offsetBy(dx: 0.6, dy: 0.8), cornerRadius: 1), with: .color(.black.opacity(0.12)))
        context.fill(Path(roundedRect: frame, cornerRadius: 1), with: .color(paper))
        let image = CGRect(x: -8.5, y: 3, width: 17, height: 19)
        context.fill(Path(image), with: .linearGradient(
            Gradient(colors: [Color(red: 0.62, green: 0.52, blue: 0.44).opacity(developed), Color(red: 0.36, green: 0.27, blue: 0.22).opacity(developed)]),
            startPoint: CGPoint(x: 0, y: image.minY), endPoint: CGPoint(x: 0, y: image.maxY)))
        var hills = Path()
        hills.move(to: CGPoint(x: image.minX, y: image.maxY))
        hills.addLine(to: CGPoint(x: -3, y: 12))
        hills.addLine(to: CGPoint(x: 1, y: 16))
        hills.addLine(to: CGPoint(x: 4, y: 13.5))
        hills.addLine(to: CGPoint(x: image.maxX, y: image.maxY))
        hills.closeSubpath()
        context.fill(hills, with: .color(Color(red: 0.20, green: 0.15, blue: 0.13).opacity(developed)))
        context.fill(Path(ellipseIn: CGRect(x: 2.5, y: 5.5, width: 3.5, height: 3.5)), with: .color(paper.opacity(0.85 * developed)))
        context.fill(Path(roundedRect: CGRect(x: -2.5, y: -2.5, width: 5, height: 5), cornerRadius: 1), with: .color(line))
    }
}
