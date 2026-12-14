import SwiftUI

struct WeatherIcon: View {
    @Environment(\.theme) private var theme
    let kind: WeatherKind
    let size: CGFloat

    var body: some View {
        let theme = theme
        Canvas { context, canvas in
            let scale = canvas.height / 24
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: (canvas.width / scale - 24) / 2, y: 0)
            Self.draw(kind, theme: theme, in: context)
        }
        .frame(width: size * Self.aspect, height: size).accessibilityLabel(kind.label)
    }

    static let aspect: CGFloat = 28.0 / 24

    private static func draw(_ kind: WeatherKind, theme: Theme, in context: GraphicsContext) {
        switch kind {
        case .clear:
            sun(CGPoint(x: 12, y: 12), radius: 5, theme: theme, in: context)
        case .partly:
            sun(CGPoint(x: 7.5, y: 8), radius: 3.8, theme: theme, in: context)
            layered(cloud(CGPoint(x: 13.5, y: 14.5), scale: 0.85), theme.cloudFlat, theme: theme, in: context)
        case .cloud:
            context.fill(cloud(CGPoint(x: 9.5, y: 9), scale: 0.6), with: .color(theme.cloudFlat))
            layered(cloud(CGPoint(x: 13.5, y: 14), scale: 0.9), theme.cloudOvercast, theme: theme, in: context)
        case .fog:
            context.fill(cloud(CGPoint(x: 12, y: 9.5), scale: 0.85), with: .color(theme.cloudFlat))
            var fog = Path()
            for (y, halfWidth) in [(18.5, 8.5), (21.5, 5.5)] {
                fog.move(to: CGPoint(x: 12 - halfWidth, y: y))
                fog.addLine(to: CGPoint(x: 12 + halfWidth, y: y))
            }
            context.stroke(fog, with: .color(theme.fogBand), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        case .rain:
            context.fill(cloud(CGPoint(x: 12, y: 9), scale: 0.85), with: .color(theme.cloudFlat))
            for p in [CGPoint(x: 6.8, y: 19), CGPoint(x: 12, y: 21), CGPoint(x: 17.2, y: 19)] {
                context.fill(drop(p), with: .color(theme.rainDrop))
            }
        case .snow:
            context.fill(cloud(CGPoint(x: 12, y: 9), scale: 0.85), with: .color(theme.cloudFlat))
            for p in [CGPoint(x: 6.8, y: 19), CGPoint(x: 12, y: 21.2), CGPoint(x: 17.2, y: 19)] {
                context.fill(Path(ellipseIn: CGRect(x: p.x - 1.3, y: p.y - 1.3, width: 2.6, height: 2.6)), with: .color(theme.snowFlake))
            }
        case .thunder:
            context.fill(cloud(CGPoint(x: 12, y: 9), scale: 0.85), with: .color(theme.cloudStorm))
            var bolt = Path()
            bolt.addLines([CGPoint(x: 13.4, y: 13.5), CGPoint(x: 9, y: 19), CGPoint(x: 11.8, y: 19),
                           CGPoint(x: 10.4, y: 23.4), CGPoint(x: 15.4, y: 17.4), CGPoint(x: 12.6, y: 17.4), CGPoint(x: 14.4, y: 13.5)])
            bolt.closeSubpath()
            layered(bolt, theme.sunFlat, theme: theme, in: context)
        }
    }

    private static func layered(_ shape: Path, _ color: Color, theme: Theme, in context: GraphicsContext) {
        context.drawLayer { layer in
            layer.blendMode = .destinationOut
            layer.stroke(shape, with: .color(theme.text), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
        }
        context.fill(shape, with: .color(color))
    }

    private static func sun(_ c: CGPoint, radius r: CGFloat, theme: Theme, in context: GraphicsContext) {
        var rays = Path()
        for i in 0..<8 {
            let a = Double(i) * .pi / 4
            rays.move(to: CGPoint(x: c.x + cos(a) * r * 1.45, y: c.y + sin(a) * r * 1.45))
            rays.addLine(to: CGPoint(x: c.x + cos(a) * r * 1.8, y: c.y + sin(a) * r * 1.8))
        }
        context.stroke(rays, with: .color(theme.sunFlat), style: StrokeStyle(lineWidth: max(1.2, r * 0.28), lineCap: .round))
        context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(theme.sunFlat))
    }

    private static func cloud(_ c: CGPoint, scale k: CGFloat) -> Path {
        var shape = Path()
        shape.addRoundedRect(in: CGRect(x: c.x - 9.8 * k, y: c.y - 1 * k, width: 20 * k, height: 6 * k),
                             cornerSize: CGSize(width: 3 * k, height: 3 * k))
        for (dx, dy, r) in [(-5.6, 0.0, 4.0), (0.6, -2.5, 5.5), (6.2, 0.5, 3.5)] {
            shape.addEllipse(in: CGRect(x: c.x + dx * k - r * k, y: c.y + dy * k - r * k, width: 2 * r * k, height: 2 * r * k))
        }
        return shape
    }

    private static func drop(_ p: CGPoint) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: p.x, y: p.y - 2.6))
        path.addCurve(to: CGPoint(x: p.x, y: p.y + 1.5), control1: CGPoint(x: p.x + 2.4, y: p.y),
                      control2: CGPoint(x: p.x + 1.6, y: p.y + 1.5))
        path.addCurve(to: CGPoint(x: p.x, y: p.y - 2.6), control1: CGPoint(x: p.x - 1.6, y: p.y + 1.5),
                      control2: CGPoint(x: p.x - 2.4, y: p.y))
        return path
    }
}
