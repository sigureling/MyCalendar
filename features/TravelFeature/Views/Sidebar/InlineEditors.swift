import SwiftUI

struct TripDatesButton: View {
    let tripID: UUID
    @Environment(TravelStore.self) private var store
    @State private var editing = false
    @State private var hovered = false

    var body: some View {
        let trip = store.trip(tripID)
        let range = Fmt.shortTripRange(start: trip?.startDate, end: trip?.endDate)
        Button { editing.toggle() } label: {
            Text(range ?? "设日期")
                .font(.caption).monospacedDigit()
                .foregroundStyle(range == nil ? .tertiary : .secondary)
                .lineLimit(1)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Capsule().fill(Color.primary.opacity(hovered || editing ? 0.08 : 0)))
        }
        .buttonStyle(.plain).fixedSize()
        .onHover { hovered = $0 }
        .help("设定出发 / 结束日期")
        .popover(isPresented: $editing, arrowEdge: .bottom) {
            HStack(spacing: 6) {
                Image(systemName: "calendar").foregroundStyle(.secondary).frame(width: 16)
                OptionalDateField(placeholder: "出发日期", date: binding(\.startDate))
                Text("–").foregroundStyle(.tertiary)
                OptionalDateField(placeholder: "结束日期", date: binding(\.endDate), from: trip?.startDate)
            }
            .font(.callout).padding(12)
        }
    }

    private func binding(_ key: WritableKeyPath<Trip, Date?>) -> Binding<Date?> {
        Binding(get: { store.trip(tripID)?[keyPath: key] }, set: { date in
            guard var trip = store.trip(tripID) else { return }
            trip[keyPath: key] = date
            if let s = trip.startDate, let e = trip.endDate, e < s { trip.endDate = s }
            store.updateTrip(trip)
        })
    }
}

struct OptionalDateField: View {
    var placeholder: String
    @Binding var date: Date?
    var from: Date? = nil

    var body: some View {
        if let value = date {
            HStack(spacing: 2) {
                DatePicker(placeholder, selection: Binding(get: { value }, set: { date = $0 }),
                           in: (from ?? .distantPast)..., displayedComponents: .date).labelsHidden().datePickerStyle(.field)
                Button { date = nil } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain).help("清除\(placeholder)")
            }
        } else {
            Button(placeholder) { date = from ?? Calendar.current.startOfDay(for: Date()) }
                .buttonStyle(.plain).foregroundStyle(.secondary).help("设定\(placeholder)")
        }
    }
}

struct NoteEditor: View {
    @Binding var text: String
    var placeholder = ""
    var quietWhenEmpty = false
    var lines: ClosedRange<Int> = 1...20
    var focusRequest = false
    var onBeginEditing: (() -> Void)? = nil
    var onEndEditing: (() -> Void)? = nil
    @FocusState private var focused: Bool
    @State private var draft = ""
    @State private var original = ""
    @State private var editorID = UUID()

    private var isQuiet: Bool {
        quietWhenEmpty && !focused && draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        TextField("", text: $draft, prompt: Text(placeholder), axis: .vertical).textFieldStyle(.plain).lineLimit(lines).focused($focused)
            .padding(.horizontal, 6).padding(.vertical, isQuiet ? 2.5 : 4).frame(maxWidth: .infinity, alignment: .topLeading)
            .contentShape(Rectangle()).onTapGesture { focused = true }
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Color.primary.opacity(focused ? 0.06 : (isQuiet ? 0 : 0.04))))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(focused ? Color.accentColor.opacity(0.6) : Color.primary.opacity(isQuiet ? 0.06 : 0.11)))
            .animation(.easeOut(duration: 0.15), value: focused)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                if focused { PendingEdit.setFrame(frame, for: editorID) }
            }
            .onExitCommand { focused = false }
            .onAppear {
                draft = text
                original = text
                requestFocus()
            }
            .onChange(of: focusRequest) { requestFocus() }
            .onChange(of: text) { if !focused { draft = text; original = text } }
            .onChange(of: focused) {
                if focused {
                    original = text
                    draft = text
                    PendingEdit.register(editorID) { [self] in commit() }
                    onBeginEditing?()
                } else {
                    PendingEdit.unregister(editorID)
                    commit()
                    onEndEditing?()
                }
            }
            .onDisappear {
                PendingEdit.unregister(editorID)
                commit()
            }
    }

    private func requestFocus() {
        guard focusRequest else { return }
        PendingEdit.focusSoon {
            if focusRequest && !focused { focused = true }
        }
    }

    private func commit() {
        guard draft != original else { return }
        original = draft
        text = draft
    }
}

struct SegmentDetail: View {
    let key: SegmentKey
    @Environment(TravelStore.self) private var store

    var body: some View {
        let segment = store.segment(for: key) ?? RouteSegment(fromStopID: key.fromStopID, toStopID: key.toStopID)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(TransportMode.allCases) { mode in
                    let selected = segment.mode == mode
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                            store.updateSegment(key, mode: selected ? nil : mode, notes: segment.notes)
                        }
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: mode.symbolName).frame(height: 16)
                            Text(mode.title).font(.caption2)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 5).foregroundStyle(selected ? mode.tint : .primary)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(selected ? mode.tint.opacity(0.18) : Color.primary.opacity(0.05)))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(selected ? mode.tint : .clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Text("交通备注").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            NoteEditor(text: Binding(get: { store.segment(for: key)?.notes ?? "" },
                                     set: { store.updateSegment(key, mode: store.segment(for: key)?.mode, notes: $0) }),
                       placeholder: "车次、航班号、换乘或票价…", lines: 2...14)
        }
        .padding(10)
    }
}

struct ExpandableNote: View {
    @Binding var text: String
    var editLines: ClosedRange<Int> = 4...80
    var help = "备注"
    var onEditingChange: ((Bool) -> Void)? = nil
    @State private var expanded = false
    @State private var hovered = false

    var body: some View {
        let hidden = hiddenLineCount
        let isEmpty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        NoteEditor(text: $text,
                   quietWhenEmpty: true, lines: expanded ? editLines : 1...1, focusRequest: expanded,
                   onBeginEditing: { setExpanded(true) },
                   onEndEditing: { setExpanded(false) })
            .foregroundStyle(expanded ? .primary : .secondary)
            .opacity(!expanded && isEmpty && !hovered ? 0.55 : 1)
            .allowsHitTesting(expanded)
            .overlay {
                if !expanded {
                    Color.clear
                        .contentShape(Rectangle()).onTapGesture(count: 2) { setExpanded(true) }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if !expanded && hidden > 0 {
                    Text("+\(hidden) 行").font(.caption2).foregroundStyle(.tertiary).padding(.horizontal, 4)
                        .background(Color(nsColor: .controlBackgroundColor), in: Capsule()).padding(3).allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.14), value: hovered)
            .help(help)
    }

    private var hiddenLineCount: Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        return trimmed.components(separatedBy: .newlines).count - 1
    }

    private func setExpanded(_ value: Bool) {
        guard expanded != value else { return }
        onEditingChange?(value)
        withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) { expanded = value }
    }
}
