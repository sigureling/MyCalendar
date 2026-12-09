import SwiftUI

struct HabitStatsView: View {
    @Environment(\.theme) private var theme
    let rows: [PlanStats.Row]
    let editingTask: UUID?
    let store: DataStore

    var body: some View {
        let split = PlanStats.leftCount(rows.count, perColumn: Theme.habitRowsPerColumn)
        let left = Array(rows.prefix(split))
        let right = Array(rows.dropFirst(split))
        ZStack {
            HStack(alignment: .top, spacing: Theme.habitColumnGap) {
                column(left)
                column(right)
            }
            if !right.isEmpty {
                Hairline(vertical: true).padding(.vertical, 2)
            }
        }
    }

    private func column(_ items: [PlanStats.Row]) -> some View {
        VStack(alignment: .leading, spacing: Theme.planRowSpacing) {
            ForEach(items, id: \.id) { row in
                HabitRowView(row: row, editing: editingTask == row.id, store: store, style: theme.style).equatable()
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

private struct HabitHeatStrip: View {
    @Environment(\.theme) private var theme
    let row: PlanStats.Row
    let hovered: Bool
    let onToggleToday: () -> Void
    let onToggleYesterday: () -> Void

    private var doneCount: Int {
        row.past.filter { $0 }.count + (row.done ? 1 : 0)
    }

    private var summaryHelp: String {
        let base = "近 7 天 \(doneCount)/\(PlanStats.window)"
        return row.streak >= 2 ? "\(base) · 连续 \(row.streak) 天" : base
    }

    var body: some View {
        let fullWeek = row.done && row.past.allSatisfy { $0 }
        HStack(spacing: Theme.heatBarSpacing) {
            ForEach(0..<PlanStats.window, id: \.self) { day in
                let isToday = day == row.past.count
                let isYesterday = day == row.past.count - 1
                let done = isToday ? row.done : row.past[day]
                if isToday {
                    bar(done: done, emphasized: fullWeek || done, interactive: false, today: true)
                        .frame(height: Theme.planRowHeight)
                        .clickToggle(onToggleToday)
                        .help(row.todayHelp)
                } else if isYesterday, row.yesterdayEditable {
                    bar(done: done, emphasized: fullWeek, interactive: hovered, today: false)
                        .frame(height: Theme.planRowHeight)
                        .clickToggle(onToggleYesterday)
                        .help("昨天")
                } else {
                    bar(done: done, emphasized: fullWeek, interactive: false, today: false)
                }
            }
        }
        .help(summaryHelp)
    }

    private func bar(done: Bool, emphasized: Bool, interactive: Bool, today: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.tileRadius == 0 ? 0 : 2.5, style: .continuous)
        let fill: Color = done
            ? theme.done.opacity(emphasized ? 1 : 0.82)
            : (today ? theme.todayFill : theme.faint)
        return shape
            .fill(fill)
            .overlay {
                if !done && (interactive || today) {
                    shape.strokeBorder(
                        theme.secondaryText.opacity(interactive ? 0.72 : 0.35),
                        lineWidth: interactive ? 0.9 : 0.6
                    )
                }
            }
            .frame(width: Theme.heatBarWidth, height: Theme.heatBarHeight)
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: done)
            .animation(.easeOut(duration: 0.14), value: interactive)
    }
}

private struct HabitRowView: View {
    @Environment(\.theme) private var theme
    let row: PlanStats.Row
    let editing: Bool
    let store: DataStore
    let style: VisualStyle
    @State private var hovered = false

    var body: some View {
        HStack(spacing: 5) {
            DoneCircle(done: row.done) {
                store.toggle(.daily, id: row.id)
            }
            .help(row.todayHelp)

            HabitName(task: row.task, done: row.done, editing: editing, store: store)
            .overlay(alignment: .trailing) {
                if hovered && !editing {
                    HStack(spacing: 0) {
                        LinearGradient(colors: [Color.clear, theme.planTile], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 10)
                            .allowsHitTesting(false)
                        Button { store.removeTask(TaskReference(target: .daily, id: row.id)) } label: {
                            Image(systemName: "trash")
                                .font(.system(size: Theme.smallSize))
                                .foregroundStyle(theme.secondaryText)
                                .frame(width: 16, height: 16)
                                .background(theme.planTile.opacity(0.92),
                                            in: RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("删除此项（可撤销）")
                    }
                    .transition(.opacity)
                }
            }

            HabitHeatStrip(
                row: row,
                hovered: hovered,
                onToggleToday: { store.toggle(.daily, id: row.id) },
                onToggleYesterday: { store.toggleHabit(row.id, on: PlanStats.yesterdayKey(store.today)) }
            )
        }
        .padding(.horizontal, 4)
        .frame(height: Theme.planRowHeight)
        .hoverHighlight($hovered)
    }
}

private struct HabitName: View {
    @Environment(\.theme) private var theme
    let task: TaskItem
    let done: Bool
    let editing: Bool
    let store: DataStore

    var body: some View {
        if editing {
            TaskEditorView(initialText: task.text, caretLine: nil, target: .daily,
                           store: store, field: .title(task.id), fontSize: Theme.planTextSize)
        } else {
            let span = TimePrefix.parse(task.text)
            HStack(spacing: 5) {
                if let time = span?.timeText {
                    Text(time).font(.system(size: Theme.smallSize, weight: .medium, design: Theme.monoDesign)).monospacedDigit()
                        .foregroundStyle(done ? theme.doneText : theme.timeText).lineLimit(1)
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(theme.timeTagFill, in: RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous))
                        .fixedSize()
                }
                TaskTitleText(text: span?.title ?? task.title, help: task.text, dimmed: false, size: Theme.planTextSize)
                    .opacity(done ? 0.72 : 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { store.beginEditing(.daily, field: .title(task.id)) }
        }
    }
}

extension PlanStats.Row {
    var todayHelp: String { streak >= 2 ? "今天（已连续 \(streak) 天）" : "今天" }
}

extension HabitRowView: @MainActor Equatable {
    static func == (lhs: HabitRowView, rhs: HabitRowView) -> Bool {
        lhs.row == rhs.row && lhs.editing == rhs.editing && lhs.style == rhs.style
    }
}
