import SwiftUI
import MapKit
import FeatureKit

enum SidebarItem: Hashable {
    case places
    case trip(UUID)
}

enum ItemSelection: Hashable {
    case place(UUID)
    case stop(UUID)
    case segment(SegmentKey)
}

enum DragPayload {
    case stop(UUID)
    case place(UUID)

    init?(_ text: String) {
        let parts = text.split(separator: ":", maxSplits: 1)
        guard parts.count == 2, let id = UUID(uuidString: String(parts[1])) else { return nil }
        switch parts[0] {
        case "stop": self = .stop(id)
        case "place": self = .place(id)
        default: return nil
        }
    }

    var text: String {
        switch self {
        case .stop(let id): "stop:\(id.uuidString)"
        case .place(let id): "place:\(id.uuidString)"
        }
    }
}

struct DayRowID: Hashable {
    var tripID: UUID
    var day: Int
}

struct SearchResult {
    var name: String
    var address: String?
    var coordinate: CLLocationCoordinate2D
    var countryCode: String?
    var region: String?
}

enum PendingDeletion: Equatable {
    case trip(UUID)
    case place(UUID)
}

@MainActor
@Observable
final class AppModel {
    let store: TravelStore

    var sidebar: SidebarItem? {
        didSet {
            guard sidebar != oldValue else { return }
            selection = nil
            tripCollapsed = false
            if sidebar == .places { placesExpanded = true }
            if case .trip = sidebar { tripsExpanded = true }
            focusCameraOnSidebar()
        }
    }

    var placesExpanded = false { didSet { if !placesExpanded { expandedPlaceGroups = [] } } }
    var tripsExpanded = true
    var tripCollapsed = false
    var placeScope: PlaceScope?
    var expandedPlaceGroups: Set<PlaceScope> = []

    var selection: ItemSelection? {
        didSet {
            guard selection != oldValue else { return }
            revealSelectionInSidebar()
            focusCameraOnSelection()
        }
    }

    private(set) var routeDraft: [UUID]?
    private(set) var isDrawingRoute = false
    var renamingTripID: UUID?
    var camera: MapCameraPosition = .region(MapFit.defaultRegion)
    @ObservationIgnored var visibleRegion: MKCoordinateRegion?
    var draftCameraVersion = 0
    var searchResult: SearchResult?
    var searchFocusToken = 0
    var pendingDeletion: PendingDeletion?
    var isExporting = false
    var alertMessage: String?
    var reading: PDFReading?

    init(store: TravelStore) {
        self.store = store
        sidebar = store.trips.first.map { .trip($0.id) } ?? .places
    }

    var currentTripID: UUID? {
        if case .trip(let id) = sidebar, store.trip(id) != nil { return id }
        return nil
    }

    var selectedPlaceID: UUID? {
        if case .place(let id) = selection { return id }
        return nil
    }

    var selectedStopID: UUID? {
        if case .stop(let id) = selection { return id }
        return nil
    }

    var selectedSegment: SegmentKey? {
        if case .segment(let key) = selection { return key }
        return nil
    }

    func newTrip() {
        let trip = store.createTrip(name: defaultTripName)
        sidebar = .trip(trip.id)
        renamingTripID = trip.id
    }

    private var defaultTripName: String { "新的旅行 \(store.trips.count + 1)" }

    private func show(_ item: SidebarItem) {
        if sidebar != item { sidebar = item }
    }

    func toggle(_ item: ItemSelection, inTrip tripID: UUID) {
        show(.trip(tripID))
        selection = selection == item ? nil : item
    }

    func togglePlace(_ placeID: UUID) {
        show(.places)
        selection = selection == .place(placeID) ? nil : .place(placeID)
    }

    func collapseSelection() {
        selection = nil
        focusCameraOnSidebar()
    }

    func selectTrip(_ tripID: UUID) {
        if sidebar != .trip(tripID) {
            sidebar = .trip(tripID)
        } else {
            tripCollapsed.toggle()
            collapseSelection()
        }
    }

    func focusSearch() { searchFocusToken += 1 }

    func searchForStop(in tripID: UUID) {
        show(.trip(tripID))
        focusSearch()
    }

    var tripsByDate: [Trip] {
        store.trips.enumerated().sorted { a, b in
            let x = a.element.startDate ?? .distantFuture, y = b.element.startDate ?? .distantFuture
            return x != y ? x > y : a.offset > b.offset
        }.map(\.element)
    }

    func addSearchResult(toCurrentTrip: Bool) {
        guard let result = searchResult else { return }
        let place = Place(name: result.name, address: result.address,
                          latitude: result.coordinate.latitude, longitude: result.coordinate.longitude,
                          countryCode: result.countryCode, region: result.region)
        searchResult = nil
        if toCurrentTrip, let tripID = currentTripID, let stop = store.addPlace(place, to: tripID) {
            selectStop(stop.id, in: tripID)
            return
        }
        store.addPlace(place)
        if isDrawingRoute, var draft = routeDraft {
            draft.append(place.id)
            updateDraft(draft)
            return
        }
        guard sidebar == .places else { return }
        selection = .place(place.id)
    }

    func addExistingPlace(_ placeID: UUID, to tripID: UUID) {
        guard let stop = store.addStop(placeID: placeID, to: tripID) else { return }
        selectStop(stop.id, in: tripID)
    }

    private func selectStop(_ stopID: UUID, in tripID: UUID) {
        show(.trip(tripID))
        selection = .stop(stopID)
    }

    func drop(_ text: String, onDay day: Int, before target: UUID? = nil, in tripID: UUID) -> Bool {
        switch DragPayload(text) {
        case .stop(let id)? where store.stop(id, in: tripID) != nil:
            withAnimation { store.moveStop(id, toDay: day, before: target, in: tripID) }
            return true
        case .place(let id)?:
            guard let stop = store.addStop(placeID: id, toDay: day, before: target, in: tripID) else { return false }
            selectStop(stop.id, in: tripID)
            return true
        default:
            return false
        }
    }

    private func revealSelectionInSidebar() {
        switch selection {
        case .place(let id):
            guard let place = store.place(id) else { return }
            if let scope = placeScope, !scope.contains(place) { placeScope = nil }
            placesExpanded = true
            expandedPlaceGroups.insert(.country(place.countryCode))
            if let region = place.region { expandedPlaceGroups.insert(.ukRegion(region)) }
        case .stop, .segment:
            tripCollapsed = false
            tripsExpanded = true
        case nil:
            break
        }
    }

    func showPlaces(in scope: PlaceScope?) {
        placeScope = scope
        if sidebar != .places {
            sidebar = .places
        } else {
            collapseSelection()
        }
    }

    var visiblePlaces: [Place] {
        guard let placeScope else { return store.places }
        return store.places.filter(placeScope.contains)
    }

    func toggleExpanded(_ scope: PlaceScope) {
        if expandedPlaceGroups.contains(scope) { expandedPlaceGroups.remove(scope) } else { expandedPlaceGroups.insert(scope) }
    }

    func removeStop(_ stopID: UUID, from tripID: UUID) {
        if currentTripID == tripID {
            switch selection {
            case .stop(let id) where id == stopID:
                selection = nil
            case .segment(let key) where key.fromStopID == stopID || key.toStopID == stopID:
                selection = nil
            default:
                break
            }
        }
        store.removeStop(stopID, from: tripID)
    }

    func requestDeleteSelection() {
        switch selection {
        case .place(let id): pendingDeletion = .place(id)
        case .stop(let id): if let tripID = currentTripID { removeStop(id, from: tripID) }
        case .segment: break
        case nil: if let id = currentTripID { pendingDeletion = .trip(id) }
        }
    }

    var canDeleteSelection: Bool {
        switch selection {
        case .place, .stop: true
        case .segment: false
        case nil: currentTripID != nil
        }
    }

    func confirmDelete() {
        guard let target = pendingDeletion else { return }
        switch target {
        case .trip(let id):
            store.deleteTrip(id)
            sidebar = store.trips.first.map { .trip($0.id) } ?? .places
        case .place(let id):
            deletePlace(id)
        }
        pendingDeletion = nil
    }

    func deletePlace(_ id: UUID) {
        if selection == .place(id) { selection = nil }
        if let tripID = currentTripID {
            switch selection {
            case .stop(let stopID) where store.stop(stopID, in: tripID)?.placeID == id:
                selection = nil
            case .segment(let key):
                let touches = [key.fromStopID, key.toStopID].contains { store.stop($0, in: tripID)?.placeID == id }
                if touches { selection = nil }
            default:
                break
            }
        }
        store.deletePlace(id)
    }

    func startDrawingRoute() {
        routeDraft = []
        isDrawingRoute = true
        searchResult = nil
        setCamera(MapFit.position(store.places.map(\.coordinate)) ?? .region(MapFit.defaultRegion))
    }

    func appendToDraft(_ placeID: UUID) {
        guard var draft = routeDraft, draft.last != placeID, store.place(placeID) != nil else { return }
        draft.append(placeID)
        updateDraft(draft)
    }

    func undoLastDraftStop() {
        guard var draft = routeDraft, !draft.isEmpty else { return }
        draft.removeLast()
        updateDraft(draft)
    }

    private func updateDraft(_ draft: [UUID]) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { routeDraft = draft }
    }

    func cancelDrawingRoute() {
        routeDraft = nil
        isDrawingRoute = false
        focusCameraOnSidebar()
    }

    func finishDrawingRoute(name: String) {
        guard let draft = routeDraft, !draft.isEmpty else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trip = store.createTrip(name: trimmed.isEmpty ? defaultTripName : trimmed, placeIDs: draft)
        routeDraft = nil
        isDrawingRoute = false
        sidebar = .trip(trip.id)
    }

    func exportCurrentTrip() {
        guard let tripID = currentTripID, !isExporting else { return }
        isExporting = true
        Task {
            defer { isExporting = false }
            do {
                guard let url = try await PDFExportController.export(tripID: tripID, store: store) else { return }
                let document = try PDFFile.open(url)
                present(PDFReading(title: url.deletingPathExtension().lastPathComponent, document: document,
                                   stage: ScrollStage(document: document, background: .underPageBackgroundColor)))
            } catch {
                alertMessage = "导出失败：\(error.localizedDescription)"
            }
        }
    }

    private func present(_ next: PDFReading) {
        next.onClose = { [weak self] in self?.closeReading() }
        reading = next
    }

    func closeReading(restoreWindow: Bool = true) {
        reading?.close(restoreWindow: restoreWindow)
        reading = nil
    }

    func focusCameraOnSidebar() {
        let coords: [CLLocationCoordinate2D]
        switch sidebar {
        case .trip(let id): coords = store.itinerary(in: id).map(\.place.coordinate)
        case .places: coords = visiblePlaces.map(\.coordinate)
        case nil: coords = []
        }
        setCamera(MapFit.position(coords) ?? .region(MapFit.defaultRegion))
    }

    func focusCameraOnSelection() {
        switch selection {
        case .place, .stop:
            guard let place = selectedPlace else { return }
            let region = MKCoordinateRegion(center: place.coordinate,
                                            span: MKCoordinateSpan(latitudeDelta: 1.2, longitudeDelta: 1.8))
            setCamera(.region(region))
        case .segment(let key):
            let coords = [key.fromStopID, key.toStopID].compactMap { id in
                store.stop(id, in: key.tripID).flatMap { store.place($0.placeID) }?.coordinate
            }
            if let position = MapFit.position(coords) { setCamera(position) }
        case nil:
            break
        }
    }

    var selectedPlace: Place? {
        switch selection {
        case .place(let id): return store.place(id)
        case .stop(let id):
            guard let tripID = currentTripID, let stop = store.stop(id, in: tripID) else { return nil }
            return store.place(stop.placeID)
        default: return nil
        }
    }

    func reveal(_ item: ItemSelection, inTrip tripID: UUID) {
        show(.trip(tripID))
        reveal(item)
    }

    func reveal(_ item: ItemSelection) {
        if selection == item {
            focusCameraOnSelection()
        } else {
            selection = item
        }
    }

    func updateVisibleRegion(_ region: MKCoordinateRegion) {
        visibleRegion = region
        if isDrawingRoute { draftCameraVersion &+= 1 }
    }

    private func setCamera(_ position: MapCameraPosition) {
        withAnimation(.easeInOut(duration: 0.6)) { camera = position }
    }
}
