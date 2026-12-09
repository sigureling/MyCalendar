import SwiftUI

struct TripSection: View {
    let trip: Trip
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store

    var body: some View {
        let isCurrent = model.sidebar == .trip(trip.id)

        let expanded = isCurrent && !model.tripCollapsed

        DisclosureRow(isExpanded: expanded, isSelected: isCurrent && model.selection == nil,
                      toggle: { model.selectTrip(trip.id) },
                      select: { model.selectTrip(trip.id) }) {
            Image(systemName: isCurrent ? "suitcase.fill" : "suitcase").foregroundStyle(Color.accentColor).frame(width: 18)
            if model.renamingTripID == trip.id {
                TripNameField(trip: trip)
            } else {
                Text(trip.name.isEmpty ? "未命名旅行" : trip.name).lineLimit(1)
                    .onTapGesture(count: 2) { model.renamingTripID = trip.id }
                    .onTapGesture(count: 1) {
                        if model.sidebar != .trip(trip.id) {
                            model.sidebar = .trip(trip.id)
                        } else if model.tripCollapsed {
                            model.tripCollapsed = false
                        } else if model.selection != nil {
                            model.collapseSelection()
                        }
                    }
            }
            Spacer(minLength: 4)
            TripDatesButton(tripID: trip.id)
            if isCurrent {
                if model.isExporting {
                    ProgressView().controlSize(.small).frame(width: 18, height: 18)
                } else {
                    RowButton(symbol: "square.and.arrow.up", help: "导出 PDF（⇧⌘E）", action: model.exportCurrentTrip)
                }
                RowButton(symbol: "trash", help: "删除旅行") { model.pendingDeletion = .trip(trip.id) }
            }
        }

        if expanded {
            TripSummary(trip: trip)
            days
            addRow.padding(.leading, 8)
        }
    }

    private var days: some View {
        let items = store.itinerary(in: trip.id)
        let segments = store.activeSegments(in: trip.id)
        let placeByStop = Dictionary(items.map { ($0.stop.id, $0.place) }, uniquingKeysWith: { a, _ in a })
        let itemByIndex = Dictionary(items.map { ($0.index, $0) }, uniquingKeysWith: { a, _ in a })
        let timeline = trip.timeline
        let arrivals = timeline.map(\.startDay)
        var coveringStopByNight: [Int: Int] = [:]
        for (index, slot) in timeline.enumerated() where slot.nights > 0 {
            for night in slot.startDay..<slot.endDay {
                coveringStopByNight[night] = index
            }
        }
        let lastDay = max(trip.displayedNights, 1)
        let itemsByDay = Dictionary(grouping: items, by: { arrivals[$0.index] })
        return ForEach(0...lastDay, id: \.self) { day in
            let dayItems = itemsByDay[day] ?? []
            let coveringIndex = coveringStopByNight[day]
            let staying = coveringIndex.flatMap { itemByIndex[$0] }
            let isDeparture = day == lastDay
            let prevLodging: String? = (!isDeparture && trip.lodging[day] == nil && day > 0
                && coveringIndex != nil && coveringIndex == coveringStopByNight[day - 1])
                ? trip.lodging[day - 1].flatMap { $0.isEmpty ? nil : $0 } : nil
            DayBlock(trip: trip, day: day, isDeparture: isDeparture,
                     color: staying.map { Color.stop($0.index) } ?? .secondary,
                     sameStopPrevLodging: prevLodging) {
                ForEach(dayItems, id: \.stop.id) { item in
                    if item.index > 0, segments.indices.contains(item.index - 1) {
                        let segment = segments[item.index - 1]
                        segmentRow(segment, km: placeByStop[segment.fromStopID].map { Geo.distanceKm($0, item.place) })
                    }
                    StopCard(tripID: trip.id, stop: item.stop, place: item.place, number: item.index + 1)
                }
                if dayItems.isEmpty {
                    Text(emptyText(day: day, lastDay: lastDay, staying: staying?.place))
                        .font(.caption).foregroundStyle(.secondary).padding(.top, 2)
                }
            }
            .id(DayRowID(tripID: trip.id, day: day))
        }
    }

    private func emptyText(day: Int, lastDay: Int, staying: Place?) -> String {
        if let staying { return "住在 \(staying.name)" }
        return day == lastDay && !trip.stops.isEmpty ? "返程" : "未安排"
    }

    private func segmentRow(_ segment: RouteSegment, km: Double?) -> some View {
        let key = SegmentKey(tripID: trip.id, fromStopID: segment.fromStopID, toStopID: segment.toStopID)
        let open = model.sidebar == .trip(trip.id) && model.selectedSegment == key
        return VStack(alignment: .leading, spacing: 0) {
            SegmentConnector(segment: segment, km: km, isSelected: open) {
                withAnimation(.easeInOut(duration: 0.15)) { model.toggle(.segment(key), inTrip: trip.id) }
            }
            if open {
                SegmentDetail(key: key)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.accentColor.opacity(0.06)))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.accentColor.opacity(0.35)))
                    .padding(.bottom, 4)
            }
        }
    }

    private var addRow: some View {
        let inThisTrip = Set(trip.stops.map(\.placeID))
        let used = store.placeIDsInTrips
        let all = store.allPlaces
        let unused = all.filter { !used.contains($0.id) }
        let others = all.filter { used.contains($0.id) }
        return HStack(spacing: 2) {
            Button { model.searchForStop(in: trip.id) } label: {
                Label(trip.stops.isEmpty ? "添加第一站" : "添加一站", systemImage: "plus").font(.callout)
            }
            .buttonStyle(.borderless).help("搜索新地点（⌘F）")
            if !all.isEmpty {
                existingMenu(unused: unused, others: others, inThisTrip: inThisTrip)
            }
        }
    }

    private func existingMenu(unused: [Place], others: [Place], inThisTrip: Set<UUID>) -> some View {
        Menu {
            if !unused.isEmpty {
                Section("未加入旅行的地点") {
                    ForEach(unused) { place in
                        Button(place.name) { model.addExistingPlace(place.id, to: trip.id) }
                    }
                }
            }
            if !others.isEmpty {
                Section("其他地点") {
                    ForEach(others) { place in
                        Button(inThisTrip.contains(place.id) ? "\(place.name)（已在本次旅行，再次加入）" : place.name) {
                            model.addExistingPlace(place.id, to: trip.id)
                        }
                    }
                }
            }
        } label: {
            Text("已有地点").font(.callout)
        }
        .menuStyle(.borderlessButton).fixedSize().help("从已保存的地点中选择")
    }
}

struct StopCard: View {
    let tripID: UUID
    let stop: Stop
    let place: Place
    let number: Int
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store
    @State private var targeted = false
    @State private var hovered = false
    @State private var editingNote = false

    var body: some View {
        let selected = model.sidebar == .trip(tripID) && model.selectedStopID == stop.id
        let stopColor = Color.stop(number - 1)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                NumberBadge(number: number, color: stopColor, highlighted: selected, size: 22)
                if let flag = Geo.flag(place.countryCode) { Text(flag).font(.caption) }
                Text(place.name).font(.body.weight(.medium)).lineLimit(2)
                Spacer(minLength: 0)
                NightsStepper(nights: stop.nights, pinned: selected) { delta in
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.8)) {
                        _ = store.adjustNights(of: stop.id, by: delta, in: tripID)
                    }
                }
                RowButton(symbol: "xmark", help: "移出本次旅行") { model.removeStop(stop.id, from: tripID) }
                    .opacity(hovered || selected ? 1 : 0)
                    .allowsHitTesting(hovered || selected)
            }
            .contentShape(Rectangle()).onTapGesture { model.reveal(.stop(stop.id), inTrip: tripID) }
            .draggable(DragPayload.stop(stop.id).text) { Label(place.name, systemImage: "mappin").padding(6) }
            if !stop.notes.isEmpty || selected || editingNote {
                ExpandableNote(text: notes, help: "备注", onEditingChange: { editingNote = $0 })
                    .font(.callout).padding(.leading, 28)
            }
        }
        .padding(8).background(RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(Color(nsColor: .controlBackgroundColor).opacity(selected ? 1 : 0.92)))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
            .strokeBorder(targeted ? Color.accentColor : (selected ? Color.orange.opacity(0.8) : (hovered ? stopColor.opacity(0.35) : Color.primary.opacity(0.06))),
                          lineWidth: targeted ? 2 : (selected ? 1.4 : 0.8)))
        .shadow(color: .black.opacity(hovered || selected ? 0.06 : 0.02), radius: hovered || selected ? 3 : 1, y: 1)
        .padding(.vertical, 2)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
        .animation(.easeOut(duration: 0.16), value: selected)
        .dropDestination(for: String.self) { items, _ in
            guard let trip = store.trip(tripID),
                  let index = trip.stops.firstIndex(where: { $0.id == stop.id }) else { return false }
            let day = trip.timeline[index].startDay
            return items.first.map { model.drop($0, onDay: day, before: stop.id, in: tripID) } ?? false
        } isTargeted: { targeted = $0 }
    }

    private var notes: Binding<String> {
        Binding(get: { store.stop(stop.id, in: tripID)?.notes ?? "" }, set: { value in
                    guard var updated = store.stop(stop.id, in: tripID) else { return }
                    updated.notes = value
                    store.updateStop(updated, in: tripID)
                })
    }
}

struct SegmentConnector: View {
    var segment: RouteSegment
    var km: Double?
    var isSelected: Bool
    var action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Rectangle().fill((segment.mode?.tint ?? Color.accentColor).opacity(0.55)).frame(width: 2, height: 22)
                    .padding(.leading, 18)
                Image(systemName: segment.mode?.symbolName ?? "questionmark.circle")
                    .foregroundStyle(segment.mode?.tint ?? .secondary).frame(width: 16)
                Text(segment.mode?.title ?? "交通未定").foregroundStyle(segment.mode == nil ? .secondary : .primary)
                if !segment.notes.isEmpty {
                    Text(segment.notes).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if let km, km > 0 {
                    Text(Geo.formatKm(km)).foregroundStyle(.tertiary).monospacedDigit().help("直线距离")
                }
            }
            .font(.caption).padding(.trailing, 4).background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.18) : (hovered ? Color.primary.opacity(0.06) : .clear))
                .padding(.leading, 26)
            ).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
        .help(isSelected ? "收起" : "编辑这段路线的交通方式和备注")
    }
}

private struct TripNameField: View {
    let trip: Trip
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store
    @State private var name = ""
    @State private var editorID = UUID()
    @FocusState private var focused: Bool

    var body: some View {
        TextField("旅行名称", text: $name).textFieldStyle(.roundedBorder).focused($focused).onAppear {
                name = trip.name
                PendingEdit.register(editorID) { [self] in commit() }
                PendingEdit.focusSoon {
                    if model.renamingTripID == trip.id && !focused { focused = true }
                }
            }
            .onDisappear {
                PendingEdit.unregister(editorID)
                commit()
            }
            .onSubmit(commit).onExitCommand { model.renamingTripID = nil }
            .onChange(of: focused) { if !focused { commit() } }
    }

    private func commit() {
        guard model.renamingTripID == trip.id else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, var updated = store.trip(trip.id) {
            updated.name = trimmed
            store.updateTrip(updated)
        }
        model.renamingTripID = nil
    }
}

struct NightsStepper: View {
    var nights: Int
    var pinned = false
    var change: (Int) -> Void
    @State private var hovering = false

    private var open: Bool { hovering || pinned }

    var body: some View {
        HStack(spacing: 3) {
            if open {
                button("minus", -1).disabled(nights == 0)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
            }
            Text(nights == 0 ? "路过" : "\(nights) 晚")
                .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(.secondary)
                .contentTransition(.numericText())
                .padding(.horizontal, 6).padding(.vertical, 1.5)
                .background(Capsule().fill(Color.primary.opacity(open ? 0.09 : 0.06)))
            if open {
                button("plus", 1).disabled(nights >= Stop.maxNights)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
            }
        }
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.22, dampingFraction: 0.78), value: open)
        .animation(.snappy(duration: 0.2), value: nights)
        .help("停留晚数（后面各站顺延）")
    }

    private func button(_ symbol: String, _ delta: Int) -> some View {
        Button { change(delta) } label: {
            Image(systemName: "\(symbol).circle.fill").foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
    }
}
