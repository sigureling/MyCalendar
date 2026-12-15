import SwiftUI

struct TaskList: View {
    let tasks: [TaskItem]
    let store: DataStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.planRowSpacing) {
            ForEach(DaySchedule.lines(tasks, timed: false)) { row in
                TaskRowView(line: row, store: store)
            }
            Color.clear.contentShape(Rectangle())
                .onTapGesture(count: 2) { store.beginEditing(.backlog, appendNewLine: true) }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: tasks)
    }
}

private struct TaskRowView: View {
    @Environment(\.theme) private var theme
    let line: DaySchedule.Line
    let store: DataStore
    @State private var hovered = false

    var body: some View {
        let done = line.task.done
        HStack(spacing: 4) {
            DoneCircle(done: done) { store.toggle(.backlog, id: line.id) }
            Text(line.text).font(.system(size: Theme.planTextSize, design: theme.bodyDesign))
                .foregroundStyle(done ? theme.doneText : theme.text)
                .strikethrough(done, color: theme.doneText).lineLimit(1).help(line.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { store.beginEditing(.backlog, line: line.index) }
        }
        .frame(height: Theme.planRowHeight)
        .padding(.horizontal, 3)
        .hoverHighlight($hovered)
    }
}

struct DoneCircle: View {
    @Environment(\.theme) private var theme
    let done: Bool
    let onToggle: () -> Void
    @State private var hovered = false

    var body: some View {
        let size = Theme.planCircleSize
        let shape = RoundedRectangle(cornerRadius: theme.corner(3), style: .continuous)
        shape.fill(done ? theme.done : hovered ? theme.done.opacity(0.15) : Color.clear)
            .overlay(shape.strokeBorder(done || hovered ? theme.done : theme.secondaryText, lineWidth: 1.2))
            .overlay {
                if done {
                    Image(systemName: "checkmark").font(.system(size: 7, weight: .bold))
                        .foregroundStyle(theme.onAccent).transition(.opacity)
                }
            }
            .frame(width: size, height: size)
            .padding(Theme.circleInset)
            .onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: hovered)
            .animation(.easeOut(duration: 0.16), value: done)
            .clickToggle(onToggle)
            .accessibilityLabel(done ? "取消完成" : "标为完成")
    }
}

extension View {
    func clickToggle(_ action: @escaping () -> Void) -> some View {
        Button(action: action) { contentShape(Rectangle()) }.buttonStyle(.plain)
    }

    func hoverHighlight(_ hovered: Binding<Bool>) -> some View {
        modifier(HoverHighlightModifier(hovered: hovered))
    }
}

private struct HoverHighlightModifier: ViewModifier {
    @Environment(\.theme) private var theme
    @Binding var hovered: Bool

    func body(content: Content) -> some View {
        content
            .background(hovered ? theme.hover : Color.clear, in: RoundedRectangle(cornerRadius: theme.badgeRadius))
            .contentShape(Rectangle()).onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: hovered)
    }
}
