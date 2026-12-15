import AppKit
import SwiftUI

struct HabitStatsView: View {
    @Environment(\.theme) private var theme
    let rows: [PlanStats.Row]
    let editField: EditField?
    let store: DataStore
    let width: CGFloat

    var body: some View {
        let available = max(0, width - Theme.planPaddingH * 2 - 1)
        let heat = max(available / 6, Theme.habitHeatWidth + Theme.habitCellInset * 2)
        let font = theme.nsFont(size: Theme.planTextSize, weight: .medium)
        let longest = rows.map { ($0.task.title as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        let name = min(available / 3, longest.rounded(.up) + Theme.habitCellInset * 2)
        VStack(spacing: Theme.planRowSpacing) {
            ForEach(rows, id: \.id) { row in
                HStack(spacing: 0) {
                    field(.title(row.id), row: row, text: row.text).frame(width: name)
                    Hairline(vertical: true)
                    field(.requirement(row.id), row: row, text: row.task.requirement ?? "")
                    Hairline(vertical: true)
                    HabitHeatStrip(row: row, store: store).frame(width: heat)
                }
                .frame(height: Theme.planRowHeight)
            }
        }
    }

    private func field(_ field: EditField, row: PlanStats.Row, text: String) -> some View {
        HabitField(row: row, field: field, text: text, editing: editField == field, store: store)
    }
}

private struct HabitField: View {
    @Environment(\.theme) private var theme
    let row: PlanStats.Row
    let field: EditField
    let text: String
    let editing: Bool
    let store: DataStore
    @State private var hovered = false

    var body: some View {
        let isName = field == .title(row.id)
        let showDelete = !isName && hovered && !editing
        Group {
            if editing {
                TaskEditorView(initialText: store.editText ?? text, caretLine: nil, target: .daily, store: store,
                               field: field, fontWeight: isName ? .medium : .regular)
            } else {
                Text(text).lineLimit(1)
                    .font(.system(size: Theme.planTextSize, weight: isName ? .medium : .regular, design: theme.bodyDesign))
                    .foregroundStyle(isName ? theme.text : theme.secondaryText)
                    .opacity(row.done ? 0.76 : 1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(.trailing, showDelete ? 17 : 0)
                    .contentShape(Rectangle()).onTapGesture(count: 2) { store.beginEditing(.daily, field: field) }
                    .help(text)
            }
        }
        .padding(.horizontal, Theme.habitCellInset - Theme.habitHoverInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .overlay(alignment: .trailing) {
            if showDelete {
                Button { store.removeTask(TaskReference(target: .daily, id: row.id)) } label: {
                    Image(systemName: "trash").font(.system(size: 10)).frame(width: 20, height: 20)
                        .foregroundStyle(theme.weekend).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help("删除习惯（可撤销）").accessibilityLabel("删除习惯")
            }
        }
        .hoverHighlight($hovered)
        .padding(.horizontal, Theme.habitHoverInset)
    }
}

private struct HabitHeatStrip: View {
    @Environment(\.theme) private var theme
    let row: PlanStats.Row
    let store: DataStore
    @State private var hovered = false

    var body: some View {
        let count = row.past.filter { $0 }.count + (row.done ? 1 : 0)
        let streak = row.streak >= 2 ? " · 连续 \(row.streak) 天" : ""
        HStack(spacing: 0) {
            ForEach(row.past.indices, id: \.self) { day in
                let done = row.past[day]
                if day == row.past.count - 1, row.yesterdayEditable {
                    mark(done, highlighted: hovered)
                        .clickToggle { store.toggleHabit(row.id, on: PlanStats.yesterdayKey(store.today)) }
                        .help("昨天")
                } else {
                    mark(done)
                }
            }
            mark(row.done, today: true)
                .clickToggle { store.toggle(.daily, id: row.id) }
                .help("今天\(streak)")
        }
        .onHover { hovered = $0 }
        .help("近 \(PlanStats.window) 天 \(count)/\(PlanStats.window)\(streak)")
    }

    private func mark(_ done: Bool, today: Bool = false, highlighted: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.corner(2.5), style: .continuous)
        return shape.fill(done ? theme.done : today ? theme.todayFill : theme.faint)
            .overlay {
                if !done && (today || highlighted) {
                    shape.strokeBorder(today ? theme.accent : theme.secondaryText, lineWidth: 0.9)
                }
                if done && today {
                    Image(systemName: "checkmark").font(.system(size: 7, weight: .bold)).foregroundStyle(theme.onAccent)
                }
            }
            .frame(width: Theme.heatBarWidth, height: Theme.heatBarHeight)
            .frame(width: Theme.heatBarWidth + Theme.heatBarSpacing, height: Theme.planRowHeight)
            .animation(.easeOut(duration: 0.14), value: done)
    }
}
