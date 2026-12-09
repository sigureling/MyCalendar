import Foundation
import CoreLocation

struct Place: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var address: String?
    var latitude: Double
    var longitude: Double
    var countryCode: String?
    var region: String?

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

enum TravelDay {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        f.isLenient = false
        return f
    }()

    static func format(_ date: Date) -> String { formatter.string(from: date) }

    static func parse(_ text: String) -> Date? {
        formatter.date(from: text).map { Calendar.current.startOfDay(for: $0) }
    }
}

struct Stop: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var placeID: UUID
    var nights = 1
    var notes = ""

    static let maxNights = 90

    enum CodingKeys: String, CodingKey { case id, placeID, nights, notes }

    init(id: UUID = UUID(), placeID: UUID, nights: Int = 1, notes: String = "") {
        self.id = id; self.placeID = placeID; self.nights = nights; self.notes = notes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        placeID = try c.decode(UUID.self, forKey: .placeID)
        nights = try c.decode(Int.self, forKey: .nights)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(placeID, forKey: .placeID)
        try c.encode(nights, forKey: .nights)
        if !notes.isEmpty { try c.encode(notes, forKey: .notes) }
    }
}

enum TransportMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case train, flight, bus, car, walk, bike

    var id: String { rawValue }

    var title: String {
        switch self {
        case .train: "火车"
        case .flight: "飞机"
        case .bus: "大巴"
        case .car: "自驾"
        case .walk: "步行"
        case .bike: "骑行"
        }
    }

    var symbolName: String {
        switch self {
        case .train: "tram.fill"
        case .flight: "airplane"
        case .bus: "bus.fill"
        case .car: "car.fill"
        case .walk: "figure.walk"
        case .bike: "bicycle"
        }
    }
}

struct RouteSegment: Identifiable, Codable, Hashable, Sendable {
    var fromStopID: UUID
    var toStopID: UUID
    var mode: TransportMode?
    var notes = ""

    var id: String { "\(fromStopID)-\(toStopID)" }

    enum CodingKeys: String, CodingKey { case fromStopID, toStopID, mode, notes }

    init(fromStopID: UUID, toStopID: UUID, mode: TransportMode? = nil, notes: String = "") {
        self.fromStopID = fromStopID; self.toStopID = toStopID; self.mode = mode; self.notes = notes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fromStopID = try c.decode(UUID.self, forKey: .fromStopID)
        toStopID = try c.decode(UUID.self, forKey: .toStopID)
        mode = try c.decodeIfPresent(TransportMode.self, forKey: .mode)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fromStopID, forKey: .fromStopID)
        try c.encode(toStopID, forKey: .toStopID)
        try c.encodeIfPresent(mode, forKey: .mode)
        if !notes.isEmpty { try c.encode(notes, forKey: .notes) }
    }
}

struct Trip: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var startDate: Date?
    var endDate: Date?
    var stops: [Stop] = []
    var segments: [RouteSegment] = []
    var lodging: [Int: String] = [:]

    enum CodingKeys: String, CodingKey { case id, name, startDate, endDate, stops, segments, lodging }

    init(id: UUID = UUID(), name: String, startDate: Date? = nil, endDate: Date? = nil,
         stops: [Stop] = [], segments: [RouteSegment] = [], lodging: [Int: String] = [:]) {
        self.id = id; self.name = name; self.startDate = startDate; self.endDate = endDate
        self.stops = stops; self.segments = segments; self.lodging = lodging
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        startDate = try Self.decodeDay(from: c, forKey: .startDate)
        endDate = try Self.decodeDay(from: c, forKey: .endDate)
        stops = try c.decodeIfPresent([Stop].self, forKey: .stops) ?? []
        segments = try c.decodeIfPresent([RouteSegment].self, forKey: .segments) ?? []
        lodging = try c.decodeIfPresent([Int: String].self, forKey: .lodging) ?? [:]
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        if let startDate { try c.encode(TravelDay.format(startDate), forKey: .startDate) }
        if let endDate { try c.encode(TravelDay.format(endDate), forKey: .endDate) }
        if !stops.isEmpty { try c.encode(stops, forKey: .stops) }
        if !segments.isEmpty { try c.encode(segments, forKey: .segments) }
        if !lodging.isEmpty { try c.encode(lodging, forKey: .lodging) }
    }

    private static func decodeDay(from c: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) throws -> Date? {
        guard let raw = try c.decodeIfPresent(String.self, forKey: key) else { return nil }
        guard let date = TravelDay.parse(raw) else {
            throw DecodingError.dataCorruptedError(forKey: key, in: c, debugDescription: "invalid day \(raw)")
        }
        return date
    }
}

struct StopTime: Equatable, Sendable {
    var startDay: Int
    var nights: Int
    var endDay: Int { startDay + nights }
}

extension Trip {
    var timeline: [StopTime] {
        var day = 0
        return stops.map { stop in
            defer { day += stop.nights }
            return StopTime(startDay: day, nights: stop.nights)
        }
    }

    @discardableResult
    mutating func setSegment(from: UUID, to: UUID, mode: TransportMode?, notes: String) -> Bool {
        let before = segments
        segments.removeAll { ($0.fromStopID == from && $0.toStopID == to) || ($0.fromStopID == to && $0.toStopID == from) }
        if mode != nil || !notes.isEmpty {
            segments.append(RouteSegment(fromStopID: from, toStopID: to, mode: mode, notes: notes))
        }
        return segments != before
    }

    var plannedNights: Int { stops.reduce(0) { $0 + $1.nights } }

    var spanNights: Int? {
        guard let startDate, let endDate else { return nil }
        return Calendar.current.dateComponents([.day], from: startDate, to: endDate).day
    }

    func date(ofDay day: Int) -> Date? {
        startDate.flatMap { Calendar.current.date(byAdding: .day, value: day, to: $0) }
    }

    var displayedNights: Int { max(spanNights ?? 0, plannedNights) }

    @discardableResult
    mutating func place(_ stop: Stop, onDay day: Int, before target: UUID? = nil) -> Bool {
        guard day >= 0 else { return false }
        var items = Array(zip(stops, timeline.map(\.startDay)))
        var end = plannedNights
        items.removeAll { $0.0.id == stop.id }
        if let target, let index = items.firstIndex(where: { $0.0.id == target }) {
            items.insert((stop, items[index].1), at: index)
        } else {
            let index = items.lastIndex { $0.1 <= day }.map { $0 + 1 } ?? 0
            items.insert((stop, day), at: index)
            end = max(end, day + 1)
        }
        items[0].1 = 0

        var result: [Stop] = []
        result.reserveCapacity(items.count)
        for (i, item) in items.enumerated() {
            let next = i + 1 < items.count ? items[i + 1].1 : end
            var placed = item.0
            placed.nights = next - item.1
            guard (0...Stop.maxNights).contains(placed.nights) else { return false }
            result.append(placed)
        }
        guard result != stops else { return false }
        stops = result
        return true
    }
}

enum StopPalette {
    static let colors: [(red: Double, green: Double, blue: Double)] = [
        (0.20, 0.47, 0.90), (0.09, 0.62, 0.60), (0.36, 0.64, 0.26), (0.55, 0.38, 0.86),
        (0.87, 0.34, 0.56), (0.13, 0.60, 0.84), (0.62, 0.48, 0.30), (0.36, 0.37, 0.80),
    ]

    static func color(_ index: Int) -> (red: Double, green: Double, blue: Double) {
        colors[((index % colors.count) + colors.count) % colors.count]
    }
}

struct AppData: Codable, Equatable, Sendable {
    var places: [Place] = []
    var trips: [Trip] = []

    enum CodingKeys: String, CodingKey { case places, trips }

    init(places: [Place] = [], trips: [Trip] = []) {
        self.places = places; self.trips = trips
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        places = try c.decodeIfPresent([Place].self, forKey: .places) ?? []
        trips = try c.decodeIfPresent([Trip].self, forKey: .trips) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        if !places.isEmpty { try c.encode(places, forKey: .places) }
        if !trips.isEmpty { try c.encode(trips, forKey: .trips) }
    }
}

struct SegmentKey: Hashable, Sendable {
    var tripID: UUID
    var fromStopID: UUID
    var toStopID: UUID
}
