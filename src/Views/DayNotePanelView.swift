import SwiftUI

struct DayNotePanelView: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject var store: DataStore
    let dayKey: String

    @State private var draft = ""
    @State private var editing = false
    @FocusState private var focused: Bool

    private var note: String { store.data.notes[dayKey] ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.planTitleGap + 2) {
            CardHeader("当日随记", editing: focused)
            Group {
                if editing {
                    TextEditor(text: $draft)
                        .scrollContentBackground(.hidden)
                        .focused($focused)
                        .onAppear { DispatchQueue.main.async { focused = true } }
                        .onExitCommand { focused = false }
                } else {
                    Text(draft).padding(.horizontal, 5)
                }
            }
            .font(.system(size: Theme.planTextSize + 0.5, design: theme.bodyDesign))
            .foregroundStyle(theme.text)
            .lineSpacing(4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, Theme.planPaddingH).padding(.vertical, Theme.planPaddingV + 1)
        .tileStyle(active: focused)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            editing = true
            store.editingNote = true
        }
        .onAppear { draft = note }
        .onDisappear { store.editingNote = false }
        .onChange(of: dayKey) { old, next in
            if focused {
                store.setNote(draft, on: old)
                focused = false
                store.editingNote = false
            }
            draft = store.data.notes[next] ?? ""
        }
        .onChange(of: note) { _, next in
            if !focused || draft.trimmingCharacters(in: .whitespacesAndNewlines) != next {
                draft = next
            }
        }
        .onChange(of: focused) { _, now in
            if now {
                store.finishEditing()
                store.editingNote = true
                store.registerEditorCommit { [draft] in store.setNote(draft, on: dayKey) }
            } else {
                editing = false
                store.editingNote = false
                store.setNote(draft, on: dayKey)
            }
        }
        .onChange(of: draft) { _, text in
            guard focused else { return }
            store.registerEditorCommit { store.setNote(text, on: dayKey) }
        }
    }
}
