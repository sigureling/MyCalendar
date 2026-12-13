import AppKit
import SwiftUI

struct HabitStatsView: View {
    @Environment(\.theme) private var theme
    let rows: [PlanStats.Row]
    let editField: EditField?
    let store: DataStore
    let width: CGFloat

    private var available: CGFloat {
        max(0, width - Theme.planPaddingH * 2 - 1)
    }

    private var heat: CGFloat {
        max(available / 6, Theme.habitHeatWidth + Theme.habitCellInset * 2)
    }

    private var name: CGFloat {
        let font = theme.nsFont(size: Theme.planTextSize)
        let longest = rows.map { ($0.task.title as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        return min(available / 3, longest.rounded(.up) + Theme.habitCellInset * 2)
    }

    private var requirement: CGFloat {
        max(0, available - heat - name)
    }

    var body: some View {
        HStack(spacing: 0) {
            column {
                ForEach(rows, id: \.id) { row in
                    HabitNameCell(row: row, editing: editField == .title(row.id), store: store)
                }
            }
            .frame(width: name)
            Hairline(vertical: true)
            column {
                ForEach(rows, id: \.id) { row in
                    HabitRequirementCell(row: row, editing: editField == .requirement(row.id), store: store)
                }
            }
            .frame(width: requirement)
            Hairline(vertical: true)
            column {
                ForEach(rows, id: \.id) { row in
                    HabitHeatCell(row: row, store: store)
                }
            }
            .frame(width: heat)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func column<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.planRowSpacing, content: content)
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
        let shape = RoundedRectangle(cornerRadius: theme.corner(2.5), style: .continuous)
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

private struct HabitNameCell: View {
    @Environment(\.theme) private var theme
    let row: PlanStats.Row
    let editing: Bool
    let store: DataStore
    @State private var hovered = false

    var body: some View {
        Group {
            if editing {
                TaskEditorView(initialText: row.task.text, caretLine: nil, target: .daily,
                               store: store, field: .title(row.id), fontSize: Theme.planTextSize)
            } else {
                TaskTitleText(text: row.text, dimmed: false, size: Theme.planTextSize)
                    .opacity(row.done ? 0.72 : 1)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { store.beginEditing(.daily, field: .title(row.id)) }
            }
        }
        .habitCell($hovered)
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
                .padding(.trailing, Theme.habitHoverInset)
                .transition(.opacity)
            }
        }
    }
}

private struct HabitRequirementCell: View {
    @Environment(\.theme) private var theme
    let row: PlanStats.Row
    let editing: Bool
    let store: DataStore
    @State private var hovered = false

    var body: some View {
        Group {
            if editing {
                TaskEditorView(initialText: row.task.requirement ?? "", caretLine: nil, target: .daily,
                               store: store, field: .requirement(row.id), fontSize: Theme.planTextSize)
            } else {
                Text(row.task.requirement ?? "")
                    .font(.system(size: Theme.planTextSize, design: theme.bodyDesign))
                    .foregroundStyle(theme.text)
                    .lineLimit(1).truncationMode(.tail)
                    .opacity(row.done ? 0.72 : 1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { store.beginEditing(.daily, field: .requirement(row.id)) }
            }
        }
        .habitCell($hovered)
    }
}

private struct HabitHeatCell: View {
    let row: PlanStats.Row
    let store: DataStore
    @State private var hovered = false

    var body: some View {
        HabitHeatStrip(
            row: row,
            hovered: hovered,
            onToggleToday: { store.toggle(.daily, id: row.id) },
            onToggleYesterday: { store.toggleHabit(row.id, on: PlanStats.yesterdayKey(store.today)) }
        )
        .frame(maxWidth: .infinity, alignment: .center)
        .habitCell($hovered)
    }
}

private extension View {
    func habitCell(_ hovered: Binding<Bool>) -> some View {
        padding(.horizontal, Theme.habitCellInset - Theme.habitHoverInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: Theme.planRowHeight)
            .hoverHighlight(hovered, radius: \.badgeRadius)
            .padding(.horizontal, Theme.habitHoverInset)
    }
}

extension PlanStats.Row {
    var todayHelp: String { streak >= 2 ? "今天（已连续 \(streak) 天）" : "今天" }
}
