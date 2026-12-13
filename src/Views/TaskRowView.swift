import SwiftUI

struct TaskList: View {
    let target: EditTarget
    let tasks: [TaskItem]
    let store: DataStore

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.planRowSpacing) {
            ForEach(DaySchedule.lines(tasks, timed: false)) { row in
                TaskRowView(line: row, target: target, store: store)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: tasks)
    }
}

struct TaskRowView: View {
    @Environment(\.theme) private var theme
    let line: DaySchedule.Line
    let target: EditTarget
    let store: DataStore

    @State private var hovered = false

    var body: some View {
        let task = line.task
        return HStack(alignment: .center, spacing: 6) {
            DoneCircle(done: task.done) {
                store.toggle(target, id: task.id)
            }
            .scaleEffect(hovered ? 1.15 : 1)
            TaskTitleText(text: line.text, help: task.title, dimmed: task.done, size: Theme.planTextSize)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Theme.planRowHeight, alignment: .leading)
        .padding(.horizontal, 4)
        .hoverHighlight($hovered)
        .onTapGesture(count: 2) { store.beginEditing(target, line: line.index) }
    }
}

struct TaskTitleText: View {
    @Environment(\.theme) private var theme
    let text: String
    var help: String? = nil
    var dimmed = false
    var size: CGFloat = Theme.planTextSize

    var body: some View {
        Text(text).font(.system(size: size, design: theme.bodyDesign))
            .foregroundStyle(dimmed ? theme.doneText : theme.text).strikethrough(dimmed, color: theme.doneText)
            .lineLimit(1).truncationMode(.tail).help(help ?? text)
            .animation(.easeOut(duration: 0.18), value: dimmed)
    }
}

struct DoneCircle: View {
    @Environment(\.theme) private var theme
    let done: Bool
    let onToggle: () -> Void

    @State private var hovering = false
    @State private var pressed = false
    @State private var pulse = true

    private var size: CGFloat { Theme.planCircleSize }

    private var ringColor: Color {
        if done || hovering { return theme.done }
        return theme.secondaryText
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * Theme.checkCornerRatio, style: .continuous)
        ZStack {
            if !done && hovering {
                shape.fill(theme.done.opacity(0.12))
            }
            shape.strokeBorder(ringColor, lineWidth: 1.25)
            if done {
                shape.fill(theme.done).transition(.scale(scale: 0.5).combined(with: .opacity))
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.56, weight: .bold))
                    .foregroundStyle(theme.onAccent)
                    .transition(.scale(scale: 0.35).combined(with: .opacity))
            }
        }
        .frame(width: size, height: size)
        .overlay {
            if done {
                shape.strokeBorder(theme.done, lineWidth: 1)
                    .scaleEffect(pulse ? 1.95 : 0.85)
                    .opacity(pulse ? 0 : 0.68)
                    .allowsHitTesting(false)
            }
        }
        .scaleEffect(pressed ? 0.84 : (hovering ? 1.08 : 1))
        .animation(.spring(response: 0.26, dampingFraction: 0.62), value: done)
        .animation(.spring(response: 0.20, dampingFraction: 0.72), value: pressed)
        .animation(.easeOut(duration: 0.14), value: hovering)
        .onChange(of: done) { _, isDone in
            guard isDone else { return }
            var snap = Transaction()
            snap.disablesAnimations = true
            withTransaction(snap) { pulse = false }
            withAnimation(.easeOut(duration: 0.42)) { pulse = true }
        }
        .padding(Theme.circleInset)
        .contentShape(Circle())
        .onHover { hovering = $0 }
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { value in
                pressed = abs(value.translation.width) <= 6 && abs(value.translation.height) <= 6
            }
            .onEnded { value in
                let shouldToggle = abs(value.translation.width) <= 6 && abs(value.translation.height) <= 6
                pressed = false
                if shouldToggle { onToggle() }
            })
    }
}

extension View {
    func clickToggle(_ action: @escaping () -> Void) -> some View {
        contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onEnded { value in
                if abs(value.translation.width) <= 3, abs(value.translation.height) <= 3 { action() }
            })
    }

    func hoverHighlight(_ hovered: Binding<Bool>, radius: KeyPath<Theme, CGFloat> = \.tileRadius) -> some View {
        modifier(HoverHighlightModifier(hovered: hovered, radius: radius))
    }
}

private struct HoverHighlightModifier: ViewModifier {
    @Environment(\.theme) private var theme
    @Binding var hovered: Bool
    let radius: KeyPath<Theme, CGFloat>

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: theme[keyPath: radius], style: .continuous)
                .fill(hovered ? theme.hover : Color.clear)).contentShape(Rectangle()).onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: hovered)
    }
}
