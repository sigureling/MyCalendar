import SwiftUI

struct AmbientControl: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject private var player: AmbientPlayer
    var night = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 11) {
                RainyWindow(theme: theme, playing: player.isPlaying, night: night).frame(width: 44, height: 44)
                    .shadow(color: theme.cozyShadow, radius: theme.shadowRadius == 0 ? 0 : 2,
                            x: theme.shadowOffset.width, y: theme.shadowOffset.height).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Text("雨声").font(.system(size: Theme.dayTextSize, weight: .semibold, design: theme.bodyDesign))
                        .foregroundStyle(theme.text)
                    HStack(spacing: 6) {
                        Image(systemName: "speaker.fill")
                        VolumeBar(value: $player.volume, active: player.isPlaying).help("雨声音量")
                        Image(systemName: "speaker.wave.3.fill")
                    }
                    .font(.system(size: 9)).foregroundStyle(theme.secondaryText)
                }
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.76), value: player.isPlaying)
            if let error = player.error {
                Text(error).font(.system(size: Theme.daySmallSize, design: theme.bodyDesign)).foregroundStyle(theme.secondaryText)
            }
        }
        .padding(Theme.planPaddingH).tileStyle()
    }
}

private struct VolumeBar: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject private var store: DataStore
    @Binding var value: Float
    let active: Bool
    @State private var hovered = false

    var body: some View {
        let barShape = RoundedRectangle(cornerRadius: theme.tileRadius == 0 ? 0 : 2, style: .continuous)
        GeometryReader { geo in
            let w = geo.size.width, knob: CGFloat = 12
            let track = max(1, w - knob)
            let x = CGFloat(value) * track
            ZStack(alignment: .leading) {
                let tint = active ? theme.accent : (hovered ? theme.text.opacity(0.72) : theme.secondaryText)
                barShape.fill(tint.opacity(hovered ? 0.30 : 0.22)).frame(height: 4)
                barShape.fill(tint).frame(width: x + knob / 2, height: 4)
                Circle().fill(hovered ? theme.accent : theme.cozyFrame).frame(width: knob, height: knob)
                    .scaleEffect(hovered ? 1.12 : 1)
                    .shadow(color: theme.cozyShadow, radius: theme.shadowRadius == 0 ? 0 : 1.5,
                            x: theme.shadowOffset.width / 2, y: max(0.5, theme.shadowOffset.height / 2)).offset(x: x)
            }
            .frame(maxHeight: .infinity).contentShape(Rectangle())
            .onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.14), value: hovered)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    store.isDragging = true
                    value = Float(min(max((drag.location.x - knob / 2) / track, 0), 1))
                }
                .onEnded { _ in
                    store.isDragging = false
                })
        }
        .frame(height: 14)
        .onDisappear { store.isDragging = false }
        .accessibilityElement().accessibilityLabel("雨声音量").accessibilityValue("\(Int(value * 100))%")
    }
}

private struct RainyWindow: View {
    let theme: Theme
    let playing: Bool
    let night: Bool

    var body: some View {
        let radius: CGFloat = theme.tileRadius == 0 ? 0 : min(theme.tileRadius + 2, 12.0)
        Canvas { context, size in
            context.scaleBy(x: size.width / 48, y: size.height / 48)
            let tile = Path(roundedRect: CGRect(x: 0, y: 0, width: 48, height: 48), cornerRadius: radius)
            context.clip(to: tile)
            context.fill(tile, with: .style(theme.cozyWall))

            let sky = night ? theme.cozyNight : theme.cozyDay
            let skyFill = GraphicsContext.Shading.linearGradient(sky, startPoint: CGPoint(x: 24, y: 4), endPoint: CGPoint(x: 24, y: 34))
            var glass = Path()
            glass.move(to: CGPoint(x: 9, y: 34))
            glass.addLine(to: CGPoint(x: 9, y: 19))
            glass.addArc(center: CGPoint(x: 24, y: 19), radius: 15, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            glass.addLine(to: CGPoint(x: 39, y: 34))
            glass.closeSubpath()
            context.fill(glass, with: skyFill)

            var inside = context
            inside.clip(to: glass)
            if night {
                inside.fill(Path(ellipseIn: CGRect(x: 28, y: 9, width: 7, height: 7)), with: .color(theme.cozyMoon))
                inside.fill(Path(ellipseIn: CGRect(x: 30.2, y: 7.8, width: 6.4, height: 6.4)), with: skyFill)
            } else {
                inside.fill(Path(ellipseIn: CGRect(x: 26, y: 7, width: 11, height: 11)), with: .color(theme.cozySun.opacity(0.35)))
                inside.fill(Path(ellipseIn: CGRect(x: 28, y: 9, width: 7, height: 7)), with: .color(theme.cozySun))
            }

            var rain = Path()
            let streaks: [CGPoint] = playing
                ? [CGPoint(x: 13, y: 12), CGPoint(x: 18, y: 7), CGPoint(x: 15, y: 22), CGPoint(x: 20, y: 17),
                   CGPoint(x: 27, y: 21), CGPoint(x: 32, y: 18), CGPoint(x: 35, y: 26), CGPoint(x: 24, y: 27),
                   CGPoint(x: 12, y: 29), CGPoint(x: 30, y: 29)]
                : []
            for p in streaks {
                rain.move(to: p)
                rain.addLine(to: CGPoint(x: p.x - 1.6, y: p.y + 4.2))
            }
            inside.stroke(rain, with: .color(theme.cozyRain), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            for p in [CGPoint(x: 15, y: 15), CGPoint(x: 33, y: 23), CGPoint(x: 21, y: 25)] {
                inside.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: 1.8, height: 2.3)),
                            with: .color(theme.cozyRain.opacity(playing ? 0.9 : 0.6)))
            }

            var mullion = Path()
            mullion.move(to: CGPoint(x: 24, y: 4))
            mullion.addLine(to: CGPoint(x: 24, y: 34))
            mullion.move(to: CGPoint(x: 9, y: 21))
            mullion.addLine(to: CGPoint(x: 39, y: 21))
            context.stroke(mullion, with: .color(theme.cozyFrame), lineWidth: 1.6)
            context.stroke(glass, with: .color(theme.cozyFrame), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))

            context.fill(Path(roundedRect: CGRect(x: 4, y: 33.5, width: 40, height: 4), cornerRadius: 2), with: .color(theme.cozySill))

            context.fill(Path(roundedRect: CGRect(x: 11, y: 26, width: 8, height: 7.5), cornerRadius: 2), with: .color(theme.cozyMug))
            context.stroke(Path(ellipseIn: CGRect(x: 17.6, y: 27.6, width: 3.6, height: 3.6)), with: .color(theme.cozyMug), lineWidth: 1.3)
            if playing {
                var steam = Path()
                for x in [13.5, 16.5] {
                    steam.move(to: CGPoint(x: x, y: 24.5))
                    steam.addCurve(to: CGPoint(x: x, y: 18.5), control1: CGPoint(x: x - 2.2, y: 22.5),
                                   control2: CGPoint(x: x + 2.2, y: 20.5))
                }
                context.stroke(steam, with: .color(theme.cozySteam), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
            }

            for (center, angle) in [(CGPoint(x: 31, y: 24.5), -35.0), (CGPoint(x: 35.5, y: 24), 35.0), (CGPoint(x: 33.2, y: 22), 0.0)] {
                var leaf = context
                leaf.translateBy(x: center.x, y: center.y)
                leaf.rotate(by: .degrees(angle))
                leaf.fill(Path(ellipseIn: CGRect(x: -1.8, y: -3.6, width: 3.6, height: 7.2)), with: .color(theme.cozyLeaf))
            }
            var pot = Path()
            pot.move(to: CGPoint(x: 29.5, y: 27.5))
            pot.addLine(to: CGPoint(x: 37, y: 27.5))
            pot.addLine(to: CGPoint(x: 36, y: 33.5))
            pot.addLine(to: CGPoint(x: 30.5, y: 33.5))
            pot.closeSubpath()
            context.fill(pot, with: .color(theme.cozyPot))
        }
    }
}
