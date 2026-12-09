import SwiftUI

struct PlanBarView: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject var store: DataStore

    var body: some View {
        GeometryReader { geometry in
            let layout = PlanLayout(width: geometry.size.width, spacing: Theme.sectionSpacing)
            HStack(spacing: Theme.sectionSpacing) {
                column("每日习惯", width: layout.habit, target: .daily, history: store.data.dailyHistory)
                column("待办清单", width: layout.backlog, target: .backlog)
            }
        }
        .frame(height: Theme.planHeight)
    }

    private func column(_ title: String, width: CGFloat, target: EditTarget, history: [String: [String]] = [:]) -> some View {
        let editingTask = store.editing == target ? store.editField.taskID : nil
        return PlanColumn(title: title, width: width, edit: target, tasks: store.data.tasks(for: target), history: history, today: store.today,
                          editing: store.isEditing(target, field: .list), editingTask: editingTask, caret: store.editCaretLine,
                          store: store, style: theme.style).equatable()
    }
}

private struct PlanColumn: View, @MainActor Equatable {
    @Environment(\.theme) private var theme
    let title: String
    let width: CGFloat
    let edit: EditTarget
    let tasks: [TaskItem]
    let history: [String: [String]]
    let today: Date
    let editing: Bool
    let editingTask: UUID?
    let caret: Int?
    let store: DataStore
    let style: VisualStyle

    @State private var addHovered = false

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.title == rhs.title && lhs.width == rhs.width && lhs.edit == rhs.edit
            && lhs.tasks == rhs.tasks && lhs.history == rhs.history && lhs.today == rhs.today
            && lhs.editing == rhs.editing && lhs.editingTask == rhs.editingTask
            && lhs.caret == rhs.caret && lhs.style == rhs.style
    }

    @ViewBuilder
    private func content(rows: [PlanStats.Row]) -> some View {
        if editing {
            TaskEditorView(initialText: store.editText ?? Reconcile.text(from: tasks), caretLine: caret,
                           target: edit, store: store, fontSize: Theme.planTextSize)
        } else if tasks.isEmpty {
            EmptyView()
        } else if edit == .daily {
            HabitStatsView(rows: rows, editingTask: editingTask, store: store)
        } else {
            TaskList(target: edit, tasks: tasks, store: store)
        }
    }

    var body: some View {
        let rows = edit == .daily ? PlanStats.rows(history: history, daily: tasks, today: today) : []
        let allDone = !tasks.isEmpty && (edit == .daily ? rows.allSatisfy(\.done) : tasks.allSatisfy(\.done))
        let addShape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
        VStack(alignment: .leading, spacing: Theme.planTitleGap) {
            CardHeader(title, done: allDone, editing: editing) {
                if edit.usesItemEditing {
                    Button { store.addTask(edit) } label: {
                        Image(systemName: "plus").font(.system(size: Theme.smallSize, weight: .semibold)).frame(width: 16, height: 16)
                            .foregroundStyle(addHovered ? theme.accent : theme.secondaryText)
                            .background(addHovered ? theme.todayFill : theme.hover, in: addShape)
                            .overlay(addShape.strokeBorder(addHovered ? theme.todayBorder.opacity(0.55) : Color.clear, lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                    .onHover { addHovered = $0 }
                    .animation(.easeOut(duration: 0.14), value: addHovered)
                    .help("新增一项")
                }
            }
            Group {
                if editing {
                    content(rows: rows)
                } else {
                    ScrollView(showsIndicators: false) {
                        content(rows: rows).frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                    .scrollBounceBehavior(.basedOnSize).id(edit)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, Theme.planPaddingH).padding(.vertical, Theme.planPaddingV)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).frame(width: width).clipped()
        .tileStyle(\.planTile, active: editing, done: allDone).contentShape(Rectangle())
        .onTapGesture(count: 2) {
            if !edit.usesItemEditing { store.beginEditing(edit, appendNewLine: true) }
        }
    }
}
