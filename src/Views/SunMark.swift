import SwiftUI

struct SunMark: View {
    @Environment(\.theme) private var theme
    let minute: Int
    let rising: Bool
    let k: CGFloat
    var compact = false
    private static let design = DayTimeRail.sunDesign
    private static let horizon: CGFloat = 13

    private var tone: Theme.SunTone { rising ? theme.sunrise : theme.sunset }

    var body: some View {
        let label = "\(rising ? "日出" : "日落") \(TimePrefix.clockText(minute))"
        let layout = compact ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 2))
        layout {
            sun
            Text(TimePrefix.clockText(minute)).font(.system(size: Theme.daySmallSize, weight: .semibold, design: Theme.monoDesign))
                .monospacedDigit().foregroundStyle(tone.ink).fixedSize()
        }
        .help(label).accessibilityElement(children: .ignore).accessibilityLabel(label)
    }

    private var sun: some View {
        let tone = tone
        let theme = theme
        return Canvas { context, _ in
            context.scaleBy(x: k, y: k)
            let sun = CGPoint(x: 13, y: Self.horizon)
            let r: CGFloat = 6.8
            var glow = context
            glow.addFilter(.blur(radius: 3))
            glow.fill(Path(ellipseIn: CGRect(x: sun.x - r * 1.5, y: sun.y - r * 1.5, width: r * 3, height: r * 3)), with: .color(tone.glow))
            var rays = Path()
            for degrees in [-160.0, -125, -90, -55, -20] {
                let a = degrees * .pi / 180
                rays.move(to: CGPoint(x: sun.x + cos(a) * r * 1.3, y: sun.y + sin(a) * r * 1.3))
                rays.addLine(to: CGPoint(x: sun.x + cos(a) * r * 1.65, y: sun.y + sin(a) * r * 1.65))
            }
            context.stroke(rays, with: .color(tone.ray), style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
            var disc = Path()
            disc.addArc(center: sun, radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            disc.closeSubpath()
            context.fill(disc, with: .linearGradient(tone.disc, startPoint: CGPoint(x: sun.x, y: sun.y - r), endPoint: sun))
            context.stroke(disc, with: .color(tone.ray), lineWidth: 1)
            face(CGPoint(x: sun.x, y: sun.y - 3.2), scale: 0.78, theme: theme, in: context)
            var line = Path()
            line.move(to: CGPoint(x: 1, y: Self.horizon)); line.addLine(to: CGPoint(x: Self.design.width, y: Self.horizon))
            context.stroke(line, with: .color(tone.ray), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            var water = Path()
            water.move(to: CGPoint(x: 7, y: Self.horizon + 3)); water.addLine(to: CGPoint(x: 19, y: Self.horizon + 3))
            water.move(to: CGPoint(x: 10, y: Self.horizon + 5.6)); water.addLine(to: CGPoint(x: 16, y: Self.horizon + 5.6))
            context.stroke(water, with: .color(tone.water), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
        .frame(width: Self.design.width * k, height: Self.design.height * k)
    }

    private func face(_ c: CGPoint, scale: CGFloat, theme: Theme, in context: GraphicsContext) {
        let ink = GraphicsContext.Shading.color(theme.text)
        let pen = StrokeStyle(lineWidth: 0.75 * scale, lineCap: .round)
        for side in [-1.0, 1.0] {
            let eye = CGPoint(x: c.x + side * 2.3 * scale, y: c.y - 0.4 * scale)
            if rising {
                context.fill(Path(ellipseIn: CGRect(x: eye.x - 0.6 * scale, y: eye.y - 0.9 * scale,
                                                    width: 1.2 * scale, height: 1.2 * scale)), with: ink)
            } else {
                var lid = Path()
                lid.addArc(center: CGPoint(x: eye.x, y: eye.y - 0.4 * scale), radius: 0.9 * scale,
                           startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
                context.stroke(lid, with: ink, style: pen)
            }
            context.fill(Path(ellipseIn: CGRect(x: c.x + side * 3.9 * scale - scale, y: c.y + 0.9 * scale,
                                                width: 2 * scale, height: 1.2 * scale)), with: .color(theme.blush))
        }
        var smile = Path()
        smile.addArc(center: CGPoint(x: c.x, y: c.y + 0.6 * scale), radius: 1.1 * scale,
                     startAngle: .degrees(25), endAngle: .degrees(155), clockwise: false)
        context.stroke(smile, with: ink, style: pen)
    }
}
