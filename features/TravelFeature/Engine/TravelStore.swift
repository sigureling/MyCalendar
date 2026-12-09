import Foundation
import Observation
import FeatureKit

@MainActor
@Observable
final class TravelStore {
    private(set) var places: [Place] = [] {
        didSet { rebuildPlaceIndex() }
    }
    private(set) var trips: [Trip] = []
    var lastError: String?

    @ObservationIgnored private var placeIndex: [UUID: Place] = [:]
    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private let saveDelay: Duration
    @ObservationIgnored private var hasUnsavedChanges = false
    @ObservationIgnored private var fileStamp: Date?
    @ObservationIgnored private var watcher: FileWatcher?
    @ObservationIgnored var log: ((String) -> Void)?

    init(fileURL: URL?, saveDelay: Duration = .milliseconds(500), log: ((String) -> Void)? = nil) {
        self.fileURL = fileURL
        self.saveDelay = saveDelay
        self.log = log
        load()
    }

    init(previewData: AppData) {
        fileURL = nil
        saveDelay = .zero
        places = previewData.places
        trips = previewData.trips
        rebuildPlaceIndex()
    }

    nonisolated static func readData(at url: URL) throws -> AppData {
        try decoder.decode(AppData.self, from: Data(contentsOf: url))
    }

    nonisolated static func fileURL(root: URL) -> URL { root.appendingPathComponent("modules/Travel/data.json") }

    private func rebuildPlaceIndex() {
        placeIndex = Dictionary(places.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    var placesByID: [UUID: Place] {
        _ = places
        return placeIndex
    }

    func place(_ id: UUID) -> Place? { placesByID[id] }

    func trip(_ id: UUID) -> Trip? { trips.first { $0.id == id } }

    var allPlaces: [Place] { Array(places.reversed()) }

    var placeIDsInTrips: Set<UUID> { Set(trips.flatMap { $0.stops.map(\.placeID) }) }

    nonisolated static func tripsByPlace(in trips: [Trip]) -> [UUID: [Trip]] {
        var result: [UUID: [Trip]] = [:]
        for trip in trips {
            for placeID in Set(trip.stops.map(\.placeID)) {
                result[placeID, default: []].append(trip)
            }
        }
        return result
    }

    var tripsByPlace: [UUID: [Trip]] { Self.tripsByPlace(in: trips) }

    func stop(_ stopID: UUID, in tripID: UUID) -> Stop? {
        trip(tripID)?.stops.first { $0.id == stopID }
    }

    func itinerary(in tripID: UUID) -> [(index: Int, stop: Stop, place: Place)] {
        guard let trip = trip(tripID) else { return [] }
        let lookup = placesByID
        return trip.stops.enumerated().compactMap { index, stop in
            lookup[stop.placeID].map { (index, stop, $0) }
        }
    }

    func activeSegments(in tripID: UUID) -> [RouteSegment] {
        guard let trip = trip(tripID), trip.stops.count > 1 else { return [] }
        return zip(trip.stops, trip.stops.dropFirst()).map { from, to in
            Self.resolveSegment(in: trip, from: from.id, to: to.id)
        }
    }

    func segment(for key: SegmentKey) -> RouteSegment? {
        guard let trip = trip(key.tripID),
              trip.stops.contains(where: { $0.id == key.fromStopID }),
              trip.stops.contains(where: { $0.id == key.toStopID }) else { return nil }
        return Self.resolveSegment(in: trip, from: key.fromStopID, to: key.toStopID)
    }

    nonisolated static func resolveSegment(in trip: Trip, from: UUID, to: UUID) -> RouteSegment {
        if let exact = trip.segments.first(where: { $0.fromStopID == from && $0.toStopID == to }) {
            return exact
        }
        if let reversed = trip.segments.first(where: { $0.fromStopID == to && $0.toStopID == from }) {
            return RouteSegment(fromStopID: from, toStopID: to, mode: reversed.mode, notes: reversed.notes)
        }
        return RouteSegment(fromStopID: from, toStopID: to)
    }

    @discardableResult
    func addPlace(_ place: Place) -> Place {
        places.append(place)
        didChange()
        return place
    }

    func setCountry(of placeID: UUID, countryCode: String?, region: String?) {
        guard let index = places.firstIndex(where: { $0.id == placeID }),
              places[index].countryCode != countryCode || places[index].region != region else { return }
        places[index].countryCode = countryCode
        places[index].region = region
        didChange()
    }

    func deletePlace(_ placeID: UUID) {
        for index in trips.indices {
            let removed = Set(trips[index].stops.filter { $0.placeID == placeID }.map(\.id))
            guard !removed.isEmpty else { continue }
            trips[index].stops.removeAll { removed.contains($0.id) }
            trips[index].segments.removeAll { removed.contains($0.fromStopID) || removed.contains($0.toStopID) }
        }
        places.removeAll { $0.id == placeID }
        didChange()
    }

    @discardableResult
    func createTrip(name: String = "新的旅行", placeIDs: [UUID] = []) -> Trip {
        let trip = Trip(name: name, stops: placeIDs.filter { place($0) != nil }.map { Stop(placeID: $0) })
        trips.append(trip)
        didChange()
        return trip
    }

    func updateTrip(_ trip: Trip) {
        guard let index = trips.firstIndex(where: { $0.id == trip.id }), trips[index] != trip else { return }
        trips[index] = trip
        didChange()
    }

    func deleteTrip(_ id: UUID) {
        guard trip(id) != nil else { return }
        trips.removeAll { $0.id == id }
        didChange()
    }

    @discardableResult
    func addStop(placeID: UUID, to tripID: UUID) -> Stop? {
        guard place(placeID) != nil else { return nil }
        let stop = Stop(placeID: placeID)
        return edit(tripID) { $0.stops.append(stop); return true } ? stop : nil
    }

    @discardableResult
    func addPlace(_ place: Place, to tripID: UUID) -> Stop? {
        guard trip(tripID) != nil else { return nil }
        places.append(place)
        return addStop(placeID: place.id, to: tripID)
    }

    func updateStop(_ stop: Stop, in tripID: UUID) {
        edit(tripID) { trip in
            guard let index = trip.stops.firstIndex(where: { $0.id == stop.id }), trip.stops[index] != stop else { return false }
            trip.stops[index] = stop
            return true
        }
    }

    func removeStop(_ stopID: UUID, from tripID: UUID) {
        edit(tripID) { trip in
            guard trip.stops.contains(where: { $0.id == stopID }) else { return false }
            trip.stops.removeAll { $0.id == stopID }
            trip.segments.removeAll { $0.fromStopID == stopID || $0.toStopID == stopID }
            return true
        }
    }

    func moveStop(_ stopID: UUID, toDay day: Int, before target: UUID? = nil, in tripID: UUID) {
        edit(tripID) { trip in
            guard let stop = trip.stops.first(where: { $0.id == stopID }) else { return false }
            return trip.place(stop, onDay: day, before: target)
        }
    }

    @discardableResult
    func addStop(placeID: UUID, toDay day: Int, before target: UUID? = nil, in tripID: UUID) -> Stop? {
        guard place(placeID) != nil else { return nil }
        let stop = Stop(placeID: placeID)
        return edit(tripID) { $0.place(stop, onDay: day, before: target) } ? stop : nil
    }

    func setLodging(_ text: String, night: Int, in tripID: UUID) {
        guard night >= 0 else { return }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
        edit(tripID) { trip in
            guard trip.lodging[night] != value else { return false }
            trip.lodging[night] = value
            return true
        }
    }

    func updateSegment(_ key: SegmentKey, mode: TransportMode?, notes: String) {
        edit(key.tripID) { $0.setSegment(from: key.fromStopID, to: key.toStopID, mode: mode, notes: notes) }
    }

    var snapshot: AppData { AppData(places: places, trips: trips) }

    @discardableResult
    private func edit(_ tripID: UUID, _ change: (inout Trip) -> Bool) -> Bool {
        guard let index = trips.firstIndex(where: { $0.id == tripID }), change(&trips[index]) else { return false }
        didChange()
        return true
    }

    private func load() {
        guard let fileURL, FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let decoded = try Self.readData(at: fileURL)
            places = decoded.places
            trips = decoded.trips
            fileStamp = Self.modificationDate(of: fileURL)
            log?("已加载数据：地点=\(places.count) 旅行=\(trips.count)")
        } catch {
            do {
                let backup = try CorruptFile.quarantine(fileURL)
                lastError = "数据文件无法读取，已备份为 \(backup.lastPathComponent)"
                log?("数据文件损坏，已备份为 \(backup.lastPathComponent)")
            } catch {
                lastError = "数据文件无法读取，备份失败：\(error.localizedDescription)"
                log?("数据文件损坏，备份失败：\(error.localizedDescription)")
            }
        }
    }

    func startWatchingFile() {
        guard let fileURL, watcher == nil else { return }
        watcher = FileWatcher(url: fileURL) { [weak self] in _ = self?.reloadIfChangedExternally() }
        watcher?.start()
    }

    func stopWatchingFile() { watcher = nil }

    @discardableResult
    func reloadIfChangedExternally() -> Bool {
        guard let fileURL, let stamp = Self.modificationDate(of: fileURL), stamp != fileStamp else { return false }
        guard let decoded = try? Self.readData(at: fileURL) else {
            log?("数据文件被外部改写但无法解析，忽略本次修改")
            fileStamp = stamp
            return false
        }
        saveTask?.cancel()
        saveTask = nil
        hasUnsavedChanges = false
        fileStamp = stamp
        if places != decoded.places { places = decoded.places }
        if trips != decoded.trips { trips = decoded.trips }
        log?("检测到外部修改，已重新加载：地点=\(places.count) 旅行=\(trips.count)")
        return true
    }

    nonisolated private static func modificationDate(of url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    private func didChange() {
        guard fileURL != nil else { return }
        hasUnsavedChanges = true
        saveTask?.cancel()
        saveTask = Task { [weak self, saveDelay] in
            try? await Task.sleep(for: saveDelay)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        guard let fileURL, hasUnsavedChanges else { return }
        if reloadIfChangedExternally() { return }
        do {
            try Self.writeData(snapshot, to: fileURL)
            hasUnsavedChanges = false
            fileStamp = Self.modificationDate(of: fileURL)
            watcher?.rearm()
            log?("已保存：地点=\(places.count) 旅行=\(trips.count)")
        } catch {
            lastError = "保存失败：\(error.localizedDescription)"
            log?("保存失败：\(error.localizedDescription)")
        }
    }

    nonisolated static func writeData(_ data: AppData, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(data).write(to: url, options: .atomic)
    }

    nonisolated static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    nonisolated static let decoder = JSONDecoder()
}
