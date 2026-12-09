import SwiftUI

struct FocusPanelView: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject var store: DataStore
    @EnvironmentObject var focus: FocusSession
    let dayKey: String
    @State private var hovered = false
    @State private var timeHovered = false

    var body: some View {
        let chipShape = RoundedRectangle(cornerRadius: theme.tileRadius == 0 ? 0 : 999, style: .continuous)
        VStack(spacing: Theme.planTitleGap) {
            CardHeader("沙漏") {
                if let task = focus.boundTask {
                    Spacer(minLength: 4)
                    Text(task.title)
                        .font(.system(size: Theme.smallSize, weight: .medium, design: theme.bodyDesign))
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                        .padding(.horizontal, 6).padding(.vertical, 1.5)
                        .background(chipShape.fill(theme.controlFill))
                        .help("\(task.title) \(task.timeRange)")
                }
            }
            GeometryReader { geo in
                let avail = min(geo.size.width - 2, geo.size.height)
                Group {
                    if focus.isRunning {
                        TimelineView(.periodic(from: .now, by: 1)) { content(at: $0.date, avail: avail) }
                    } else {
                        content(at: Dates.now(), avail: avail)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, Theme.planPaddingH).padding(.vertical, Theme.planPaddingV + 1)
        .tileStyle(active: focus.isRunning)
        .onChange(of: store.data.tasks(on: dayKey)) { _, updated in focus.syncTask(in: updated, dayKey: dayKey) }
    }

    @ViewBuilder
    private func content(at now: Date, avail: CGFloat) -> some View {
        if avail >= 126 {
            dial(at: now, size: min(avail, 184))
        } else {
            compactBar(at: now)
        }
    }

    private func dial(at now: Date, size: CGFloat) -> some View {
        let progress = focus.progress(at: now)
        let inset = max(9, size * 0.075)
        let btn = max(16, min(19, size * 0.105))
        let playBtn = max(20, min(23, size * 0.128))
        return ZStack {
            DialTicks(progress: progress, tint: theme.accent, idle: theme.faint, mark: theme.secondaryText.opacity(0.45))
            Circle().fill(theme.controlFill.opacity(hovered ? 0.95 : 0.68)).padding(inset)
            Circle().trim(from: 0, to: max(0.001, progress))
                .stroke(theme.accent, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(inset).opacity(progress > 0 ? 1 : 0)
            VStack(spacing: max(6, size * 0.055)) {
                timeText(now, size: max(18, size * 0.155))
                controlCluster(btn: btn, playBtn: playBtn, boxed: false)
            }
            .offset(y: size * 0.02)
        }
        .frame(width: size, height: size)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
    }

    private func compactBar(at now: Date) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.tileRadius == 0 ? 0 : 999, style: .continuous)
        return HStack(spacing: 6) {
            timeText(now, size: 15)
            controlCluster(btn: 16, playBtn: 19, boxed: true)
        }
        .padding(.horizontal, 6).padding(.vertical, 4)
        .background(shape.fill(hovered ? theme.hover.opacity(0.6) : Color.clear))
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
    }

    private func timeText(_ now: Date, size: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
        return Text(FocusTimer.format(seconds: focus.remainingSeconds(at: now)))
            .font(.system(size: size, weight: .medium, design: Theme.monoDesign)).monospacedDigit()
            .lineLimit(1).fixedSize()
            .foregroundStyle(timeHovered ? theme.accent : theme.text)
            .padding(.horizontal, 4).padding(.vertical, 1)
            .background(timeHovered ? theme.hover : Color.clear, in: shape)
            .contentShape(Rectangle())
            .onHover { timeHovered = $0 }
            .animation(.easeOut(duration: 0.14), value: timeHovered)
            .onTapGesture { focus.toggle() }
            .help(focus.isRunning ? "暂停计时" : "开始计时")
    }

    private func controlCluster(btn: CGFloat, playBtn: CGFloat, boxed: Bool) -> some View {
        let locked = focus.phase != .idle
        let boxShape = RoundedRectangle(cornerRadius: theme.tileRadius == 0 ? 0 : 999, style: .continuous)
        return HStack(spacing: 3) {
            FocusClusterButton(symbol: "minus", size: btn, help: "减 5 分钟", disabled: locked) {
                focus.adjust(by: -5)
            }
            FocusClusterButton(symbol: "plus", size: btn, help: "加 5 分钟", disabled: locked) {
                focus.adjust(by: 5)
            }
            Hairline(vertical: true).frame(height: max(10, btn * 0.56)).padding(.horizontal, 2)
            FocusPlayButton(running: focus.isRunning, size: playBtn) {
                focus.toggle()
            }
            FocusClusterButton(symbol: "arrow.counterclockwise", size: btn, help: "复位", disabled: !focus.canReset) {
                focus.reset()
            }
        }
        .padding(.horizontal, boxed ? 5 : 0).padding(.vertical, boxed ? 3 : 0)
        .background {
            if boxed {
                boxShape.fill(theme.tile)
                    .overlay(boxShape.strokeBorder(theme.divider, lineWidth: 0.5))
            }
        }
    }
}

private struct FocusClusterButton: View {
    @Environment(\.theme) private var theme
    let symbol: String
    let size: CGFloat
    let help: String
    let disabled: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.tileRadius == 0 ? 0 : size / 2, style: .continuous)
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: max(7.5, size * 0.44), weight: .semibold))
                .foregroundStyle(!disabled && hovered ? theme.text : theme.secondaryText)
                .frame(width: size, height: size)
                .background(!disabled && hovered ? theme.hover : Color.clear, in: shape)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
        .help(help)
        .disabled(disabled)
        .opacity(disabled ? 0.28 : 1)
    }
}

private struct FocusPlayButton: View {
    @Environment(\.theme) private var theme
    let running: Bool
    let size: CGFloat
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: running ? "pause.fill" : "play.fill")
                .font(.system(size: max(7.5, size * 0.41), weight: .semibold))
                .foregroundStyle(running ? theme.onAccent : theme.accent)
                .frame(width: size, height: size)
                .background(Circle().fill(running ? theme.accent : (hovered ? theme.hover : theme.todayFill)))
                .overlay(Circle().strokeBorder(running ? Color.clear : theme.todayBorder.opacity(hovered ? 0.85 : 0.45), lineWidth: hovered ? 0.8 : 0.5))
                .scaleEffect(hovered ? 1.06 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
        .help(running ? "暂停" : "开始")
    }
}

private struct DialTicks: View {
    let progress: Double
    let tint: Color
    let idle: Color
    let mark: Color

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 1
            let lit = Int((progress * 60).rounded(.down))
            for index in 0..<60 {
                let major = index % 5 == 0
                let angle = Double(index) / 60 * 2 * .pi - .pi / 2
                let outer = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
                let length: CGFloat = major ? 6 : 3.2
                let inner = CGPoint(x: center.x + cos(angle) * (radius - length), y: center.y + sin(angle) * (radius - length))
                var path = Path()
                path.move(to: inner)
                path.addLine(to: outer)
                let color = progress > 0 && index < lit ? tint : (major ? mark : idle)
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: major ? 1.4 : 1.0, lineCap: .round))
            }
        }
    }
}
