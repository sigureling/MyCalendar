import SwiftUI
import FeatureKit

struct PlacesSection: View {
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store

    var body: some View {
        let places = store.allPlaces
        let tripsByPlace = store.tripsByPlace
        let usedPlaceIDs = store.placeIDsInTrips
        DisclosureRow(isExpanded: model.placesExpanded, isSelected: isSelected(nil), toggle: { model.placesExpanded.toggle() },
                      select: { model.showPlaces(in: nil) }) {
            Label("地点", systemImage: "mappin.and.ellipse")
            Spacer()
            Text("\(places.count)").foregroundStyle(.primary).monospacedDigit()
            RowButton(symbol: "magnifyingglass", help: "搜索并保存地点（⌘F）", action: model.focusSearch)
        }
        if model.placesExpanded {
            ForEach(PlaceGrouping.groups(places)) { group in
                groupRows(group, tripsByPlace: tripsByPlace, usedPlaceIDs: usedPlaceIDs)
            }
        }
    }

    @ViewBuilder
    private func groupRows(_ group: PlaceGroup, tripsByPlace: [UUID: [Trip]], usedPlaceIDs: Set<UUID>) -> some View {
        let expanded = model.expandedPlaceGroups.contains(group.scope)
        groupDisclosure(group, expanded: expanded, usedPlaceIDs: usedPlaceIDs, indent: 16)
        if expanded {
            ForEach(group.subgroups) { sub in
                let open = model.expandedPlaceGroups.contains(sub.scope)
                groupDisclosure(sub, expanded: open, usedPlaceIDs: usedPlaceIDs, indent: 32)
                if open { ForEach(sub.loosePlaces) { placeRow($0, trips: tripsByPlace[$0.id] ?? [], indent: 48) } }
            }
            ForEach(group.loosePlaces) { placeRow($0, trips: tripsByPlace[$0.id] ?? [], indent: 32) }
        }
    }

    private func groupDisclosure(_ group: PlaceGroup, expanded: Bool, usedPlaceIDs: Set<UUID>, indent: CGFloat) -> some View {
        DisclosureRow(isExpanded: expanded, isSelected: isSelected(group.scope), toggle: { model.toggleExpanded(group.scope) },
                      select: { model.showPlaces(in: group.scope) }) {
            if case .country(let code) = group.scope { Text(Geo.flag(code) ?? "🏳️").frame(width: 20) }
            Text(group.title).lineLimit(1)
            let inTrips = group.places.filter { usedPlaceIDs.contains($0.id) }.count
            if inTrips > 0 { Text("\(inTrips) 已加入").font(.system(size: AppTypography.caption)).foregroundStyle(Color.accentColor) }
            Spacer()
            Text("\(group.places.count)").foregroundStyle(.primary).monospacedDigit()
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
                Text(place.name).font(.system(size: AppTypography.body)).lineLimit(1)
                if let address = place.address, !address.isEmpty {
                    Text(address).font(.system(size: AppTypography.caption)).foregroundStyle(.primary).lineLimit(1)
                }
                tags
            }
            Spacer(minLength: 0)
            if hovered || isSelected { RowButton(symbol: "trash", help: "删除地点", action: onDelete) }
        }
        .padding(.vertical, 3.5).padding(.horizontal, 6)
        .rowFill(selected: isSelected, hovered: hovered)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .onTapGesture(perform: onSelect)
    }

    @ViewBuilder
    private var tags: some View {
        if trips.isEmpty {
            Tag(text: "未加入旅行", color: .primary, filled: false)
        } else {
            HStack(spacing: 4) {
                ForEach(trips.prefix(2)) { Tag(text: $0.name, color: .accentColor, filled: true) }
                if trips.count > 2 { Text("+\(trips.count - 2)").font(.system(size: AppTypography.caption)).foregroundStyle(.primary) }
            }
        }
    }
}

struct Tag: View {
    var text: String
    var color: Color
    var filled: Bool

    var body: some View {
        Text(text).font(.system(size: AppTypography.caption)).lineLimit(1).padding(.horizontal, 6).padding(.vertical, 1).foregroundStyle(color)
            .background(Capsule().fill(filled ? color.opacity(0.15) : .clear))
            .overlay(Capsule().strokeBorder(filled ? .clear : color.opacity(0.6)))
    }
}
