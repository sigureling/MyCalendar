import SwiftUI

struct PlacesSection: View {
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store

    var body: some View {
        let places = store.allPlaces
        let tripsByPlace = store.tripsByPlace

        DisclosureRow(isExpanded: model.placesExpanded, isSelected: isSelected(nil), toggle: { model.placesExpanded.toggle() },
                      select: { model.showPlaces(in: nil) }) {
            Label("地点", systemImage: "mappin.and.ellipse")
            Spacer()
            Text("\(places.count)").foregroundStyle(.secondary).monospacedDigit()
            RowButton(symbol: "magnifyingglass", help: "搜索并保存地点（⌘F）", action: model.focusSearch)
        }

        if model.placesExpanded {
            ForEach(PlaceGrouping.groups(places)) { group in
                groupRows(group, indent: 16, tripsByPlace: tripsByPlace)
            }
        }
    }

    private func groupRows(_ group: PlaceGroup, indent: CGFloat, tripsByPlace: [UUID: [Trip]]) -> AnyView {
        let expanded = model.expandedPlaceGroups.contains(group.scope)
        return AnyView(Group {
            groupDisclosure(group, expanded: expanded, indent: indent, tripsByPlace: tripsByPlace)
            if expanded {
                ForEach(group.subgroups) { groupRows($0, indent: indent + 16, tripsByPlace: tripsByPlace) }
                ForEach(group.loosePlaces) { place in
                    placeRow(place, trips: tripsByPlace[place.id] ?? [], indent: indent + 16)
                }
            }
        })
    }

    private func groupDisclosure(_ group: PlaceGroup, expanded: Bool, indent: CGFloat, tripsByPlace: [UUID: [Trip]]) -> some View {
        DisclosureRow(isExpanded: expanded, isSelected: isSelected(group.scope), toggle: { model.toggleExpanded(group.scope) },
                      select: { model.showPlaces(in: group.scope) }) {
            if case .country(let code) = group.scope {
                Text(Geo.flag(code) ?? "🏳️").frame(width: 20)
            }
            Text(group.title).lineLimit(1)
            let inTrips = group.places.filter { tripsByPlace[$0.id] != nil }.count
            if inTrips > 0 {
                Text("\(inTrips) 已加入").font(.caption2).foregroundStyle(Color.accentColor)
            }
            Spacer()
            Text("\(group.places.count)").foregroundStyle(.secondary).monospacedDigit()
        }
        .padding(.leading, indent)
    }

    private func placeRow(_ place: Place, trips: [Trip], indent: CGFloat) -> some View {
        PlaceRow(place: place, trips: trips, isSelected: model.sidebar == .places && model.selectedPlaceID == place.id,
                 onSelect: { withAnimation(.easeInOut(duration: 0.15)) { model.togglePlace(place.id) } },
                 onDelete: { model.pendingDeletion = .place(place.id) })
            .padding(.leading, indent)
            .draggable(DragPayload.place(place.id).text) { Label(place.name, systemImage: "mappin").padding(6) }
    }

    private func isSelected(_ scope: PlaceScope?) -> Bool {
        model.sidebar == .places && model.selection == nil && model.placeScope == scope
    }
}

struct PlaceRow: View {
    var place: Place
    var trips: [Trip]
    var isSelected = false
    var onSelect: () -> Void
    var onDelete: () -> Void
    @State private var hovered = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            PlaceDot(inTrip: !trips.isEmpty, size: 20).padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(place.name).lineLimit(1)
                if let address = place.address, !address.isEmpty {
                    Text(address).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                tags
            }
            Spacer(minLength: 0)
            if hovered || isSelected {
                RowButton(symbol: "trash", help: "删除地点", action: onDelete)
            }
        }
        .padding(.vertical, 3.5).padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(isSelected ? Color.accentColor.opacity(0.18) : (hovered ? Color.primary.opacity(0.05) : .clear)))
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .onTapGesture(perform: onSelect)
    }

    @ViewBuilder
    private var tags: some View {
        if trips.isEmpty {
            Tag(text: "未加入旅行", color: .secondary, filled: false)
        } else {
            HStack(spacing: 4) {
                ForEach(trips.prefix(2)) { Tag(text: $0.name, color: .accentColor, filled: true) }
                if trips.count > 2 { Text("+\(trips.count - 2)").font(.caption2).foregroundStyle(.secondary) }
            }
        }
    }
}

struct Tag: View {
    var text: String
    var color: Color
    var filled: Bool

    var body: some View {
        Text(text).font(.caption2).lineLimit(1).padding(.horizontal, 6).padding(.vertical, 1).foregroundStyle(color)
            .background(Capsule().fill(filled ? color.opacity(0.15) : .clear))
            .overlay(Capsule().strokeBorder(filled ? .clear : color.opacity(0.6)))
    }
}
