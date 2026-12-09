import SwiftUI
import MapKit

struct TravelMapView: View {
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store
    @AppStorage("mapLook") private var look: MapLook = .standard

    var body: some View {
        let tripID = model.isDrawingRoute ? nil : model.currentTripID
        MapReader { proxy in
            ZStack {
                PlacesMapView(look: look)
                if model.isDrawingRoute {
                    DraftMapOverlay(proxy: proxy)
                }
            }
            .overlay(alignment: .topLeading) {
                MapSearchOverlay().padding(12)
            }
            .overlay(alignment: .topTrailing) {
                VStack(alignment: .trailing, spacing: 8) {
                    if !model.isDrawingRoute {
                        Button { model.startDrawingRoute() } label: {
                            Label("连线新建旅行", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                                .font(.callout.weight(.medium))
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .mapChip()
                        }
                        .buttonStyle(.plain)
                        .help("连成路线")
                    }
                    HStack(spacing: 2) {
                        ForEach(MapLook.allCases) { item in
                            let active = look == item
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) { look = item }
                            } label: {
                                Text(item.title)
                                    .font(.caption.weight(active ? .semibold : .regular))
                                    .foregroundStyle(active ? .primary : .secondary)
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(active ? Color.primary.opacity(0.12) : .clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .mapChip()
                    .help("底图：标准 / 卫星")
                }
                .padding(12)
            }
            .overlay(alignment: .bottom) {
                if model.isDrawingRoute {
                    RouteDraftPanel().padding(16)
                } else if let tripID, let stats = store.stats(for: tripID), stats.stopCount > 1 {
                    tripLegend(stats)
                } else if tripID == nil, !store.places.isEmpty {
                    legend
                }
            }
        }
    }

    private var legend: some View {
        HStack(spacing: 12) {
            if let scope = model.placeScope {
                Label("\(scope.title) · \(model.visiblePlaces.count) 个地点", systemImage: "line.3.horizontal.decrease.circle")
                Divider().frame(height: 12)
            }
            Label { Text("已加入旅行") } icon: { PlaceDot(inTrip: true, size: 16) }
            Label { Text("未加入旅行") } icon: { PlaceDot(inTrip: false, size: 16) }
        }
        .font(.caption).padding(.horizontal, 12).padding(.vertical, 6)
        .mapChip()
        .padding(16)
    }

    private func tripLegend(_ stats: TripStats) -> some View {
        HStack(spacing: 12) {
            Label("\(stats.stopCount) 站 · \(Geo.formatKm(stats.totalKm))", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            let modes = stats.usedModes
            if !modes.isEmpty || stats.undecidedSegments > 0 { Divider().frame(height: 12) }
            ForEach(modes) { mode in
                Label { Text(mode.title) } icon: { SegmentModeDot(mode: mode, size: 16) }
            }
            if stats.undecidedSegments > 0 {
                Label { Text("未定") } icon: { SegmentModeDot(mode: nil, size: 16) }
            }
        }
        .font(.caption).padding(.horizontal, 12).padding(.vertical, 6)
        .mapChip()
        .padding(16)
    }
}

private extension View {
    func mapChip() -> some View {
        background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.primary.opacity(0.10)))
            .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }
}

private struct PlacesMapView: View {
    let look: MapLook
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store

    var body: some View {
        @Bindable var model = model
        let tripID = model.isDrawingRoute ? nil : model.currentTripID

        Map(position: $model.camera, selection: mapSelection) {
            if model.isDrawingRoute {
                placesContent(store.places, inTrip: store.placeIDsInTrips, highlight: [], animated: false)
            } else if let tripID {
                tripContent(tripID)
            } else {
                placesContent(model.visiblePlaces, inTrip: store.placeIDsInTrips,
                              highlight: model.selectedPlaceID.map { [$0] } ?? [], animated: true)
            }

            if let result = model.searchResult {
                Marker(result.name, systemImage: "magnifyingglass", coordinate: result.coordinate).tint(.red)
            }
        }
        .mapStyle(mapStyle).onMapCameraChange(frequency: .continuous) { model.updateVisibleRegion($0.region) }
        .onTapGesture {
            if case .segment = model.selection { model.selection = nil }
        }
        .mapControls {
            MapZoomStepper()
            MapCompass()
            MapScaleView()
        }
    }

    private var mapStyle: MapStyle {
        switch look {
        case .standard: .standard(elevation: .flat, pointsOfInterest: .excludingAll)
        case .hybrid: .hybrid(elevation: .realistic, pointsOfInterest: .excludingAll)
        }
    }

    @MapContentBuilder
    private func tripContent(_ tripID: UUID) -> some MapContent {
        let itinerary = store.itinerary(in: tripID)
        let coordByStop = Dictionary(itinerary.map { ($0.stop.id, $0.place.coordinate) }, uniquingKeysWith: { first, _ in first })
        let segments = store.activeSegments(in: tripID)
        let selectedSegment = model.selectedSegment
        let highlightedStops: Set<UUID> = {
            if let s = selectedSegment { return [s.fromStopID, s.toStopID] }
            if let id = model.selectedStopID { return [id] }
            return []
        }()

        ForEach(segments) { segment in
            if let a = coordByStop[segment.fromStopID], let b = coordByStop[segment.toStopID] {
                let isSelected = selectedSegment?.fromStopID == segment.fromStopID
                    && selectedSegment?.toStopID == segment.toStopID
                let dimmed = selectedSegment != nil && !isSelected
                MapPolyline(coordinates: [a, b]).stroke(.white.opacity(dimmed ? 0.4 : 0.9),
                            style: StrokeStyle(lineWidth: isSelected ? 10 : 6, lineCap: .round))
                let tint = segment.mode?.tint ?? Color.accentColor
                MapPolyline(coordinates: [a, b]).stroke(isSelected ? Color.orange : tint.opacity(dimmed ? 0.35 : 0.9),
                            style: StrokeStyle(lineWidth: isSelected ? 5 : 3, lineCap: .round,
                                               dash: segment.mode == .flight ? [8, 7] : []))
            }
        }

        ForEach(segments) { segment in
            if let a = coordByStop[segment.fromStopID], let b = coordByStop[segment.toStopID] {
                let key = SegmentKey(tripID: tripID, fromStopID: segment.fromStopID, toStopID: segment.toStopID)
                let isSelected = selectedSegment == key
                Annotation("", coordinate: MapFit.midpoint(a, b), anchor: .center) {
                    SegmentModeDot(mode: segment.mode, highlighted: isSelected, size: isSelected ? 24 : 20)
                        .opacity(selectedSegment != nil && !isSelected ? 0.5 : 1)
                        .onTapGesture { model.toggle(.segment(key), inTrip: tripID) }
                        .help(segment.mode.map { "\($0.title)\(segment.notes.isEmpty ? "" : " · " + segment.notes)" } ?? "交通未定")
                }
                .annotationTitles(.hidden)
            }
        }

        ForEach(Array(itinerary.enumerated()), id: \.element.stop.id) { index, item in
            let highlighted = highlightedStops.contains(item.stop.id)
            Annotation(item.place.name, coordinate: item.place.coordinate, anchor: .center) {
                NumberBadge(number: index + 1, color: .stop(index), highlighted: highlighted,
                            dimmed: !highlightedStops.isEmpty && !highlighted,
                            size: highlighted ? 32 : 26).animation(.spring(duration: 0.3), value: highlighted)
            }
            .tag(item.stop.id)
        }
    }

    @MapContentBuilder
    private func placesContent(_ places: [Place], inTrip: Set<UUID>, highlight: Set<UUID>, animated: Bool) -> some MapContent {
        ForEach(places) { place in
            let highlighted = highlight.contains(place.id)
            Annotation(place.name, coordinate: place.coordinate, anchor: .center) {
                let dot = PlaceDot(inTrip: inTrip.contains(place.id), highlighted: highlighted, size: highlighted ? 30 : 24)
                    .equatable()
                if animated {
                    dot.animation(.spring(duration: 0.3), value: highlighted)
                } else {
                    dot
                }
            }
            .tag(place.id)
        }
    }

    private var mapSelection: Binding<UUID?> {
        Binding(get: {
                if model.isDrawingRoute { return nil }
                return model.currentTripID != nil ? model.selectedStopID : model.selectedPlaceID
            },
            set: { id in
                if model.isDrawingRoute {
                    if let id { model.appendToDraft(id) }
                    return
                }
                guard let id else {
                    if case .segment = model.selection { return }
                    model.selection = nil
                    return
                }
                model.reveal(model.currentTripID != nil ? .stop(id) : .place(id))
            }
        )
    }
}
