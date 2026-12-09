import Foundation

struct TripPlan: Codable, Equatable, Sendable {
    var name: String
    var startDate: String?
    var endDate: String?
    var stops: [PlanStop]
    var lodging: [String: String]?

    static let allowedKeys: Set<String> = ["name", "startDate", "endDate", "stops", "lodging"]
    static let maxLodgingNight = 366
}

struct PlanStop: Codable, Equatable, Sendable {
    var stopID: UUID?
    var placeID: UUID?
    var place: PlanPlace?
    var nights: Int?
    var notes: String?
    var transportToNext: PlanTransport?

    static let allowedKeys: Set<String> = ["stopID", "placeID", "place", "nights", "notes", "transportToNext"]
}

struct PlanPlace: Codable, Equatable, Sendable {
    var name: String
    var latitude: Double
    var longitude: Double
    var address: String?
    var countryCode: String?
    var region: String?

    static let allowedKeys: Set<String> = ["name", "latitude", "longitude", "address", "countryCode", "region"]
}

struct PlanTransport: Codable, Equatable, Sendable {
    var mode: String?
    var notes: String?

    static let allowedKeys: Set<String> = ["mode", "notes"]
}

struct AgentError: LocalizedError, Equatable {
    var message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

enum AgentAPI {
    static let reuseDistanceKm = 2.0

    static func export(tripID: UUID, from data: AppData) throws -> TripPlan {
        guard let trip = data.trips.first(where: { $0.id == tripID }) else {
            throw AgentError("找不到旅行 \(tripID)")
        }
        let stops = trip.stops.enumerated().map { index, stop -> PlanStop in
            var transport: PlanTransport?
            if index + 1 < trip.stops.count {
                let segment = TravelStore.resolveSegment(in: trip, from: stop.id, to: trip.stops[index + 1].id)
                if segment.mode != nil || !segment.notes.isEmpty {
                    transport = PlanTransport(mode: segment.mode?.rawValue, notes: segment.notes.isEmpty ? nil : segment.notes)
                }
            }
            return PlanStop(stopID: stop.id, placeID: stop.placeID, nights: stop.nights,
                            notes: stop.notes.isEmpty ? nil : stop.notes, transportToNext: transport)
        }
        let lodging = Dictionary(trip.lodging.filter { !$0.value.isEmpty }
            .map { ("\($0.key + 1)", $0.value) }, uniquingKeysWith: { a, _ in a })
        return TripPlan(name: trip.name, startDate: trip.startDate.map(TravelDay.format),
                        endDate: trip.endDate.map(TravelDay.format), stops: stops,
                        lodging: lodging.isEmpty ? nil : lodging)
    }

    static func plan(_ plan: TripPlan, into data: inout AppData) throws -> (tripID: UUID, report: [String]) {
        let (trip, report) = try fill(plan, existing: nil, data: &data)
        data.trips.append(trip)
        return (trip.id, ["新建旅行“\(trip.name)”（\(trip.stops.count) 站）"] + report)
    }

    static func modify(tripID: UUID, with plan: TripPlan, data: inout AppData) throws -> [String] {
        guard let index = data.trips.firstIndex(where: { $0.id == tripID }) else {
            throw AgentError("找不到旅行 \(tripID)")
        }
        let (trip, report) = try fill(plan, existing: data.trips[index], data: &data)
        data.trips[index] = trip
        return ["已修改旅行“\(trip.name)”（\(trip.stops.count) 站）"] + report
    }

    private static func fill(_ plan: TripPlan, existing: Trip?, data: inout AppData) throws -> (Trip, [String]) {
        var trip = existing ?? Trip(name: "")
        var places = data.places
        var report: [String] = []
        let name = plan.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw AgentError("name 不能为空") }
        let start = try parseDay(plan.startDate, field: "startDate", keeping: existing?.startDate)
        let end = try parseDay(plan.endDate, field: "endDate", keeping: existing?.endDate)
        if let start, let end, end < start { throw AgentError("endDate 不能早于 startDate") }

        var lodging: [Int: String] = [:]
        for (key, text) in plan.lodging ?? [:] {
            guard let night = Int(key), (1...TripPlan.maxLodgingNight).contains(night) else {
                throw AgentError("lodging：键应为第几晚（\"1\" = 出发当晚，最大 \(TripPlan.maxLodgingNight)），收到 “\(key)”")
            }
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                lodging[night - 1] = text
            }
        }

        let oldStops = Dictionary((existing?.stops ?? []).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var seenStopIDs = Set<UUID>()
        var stops: [Stop] = []
        var transports: [PlanTransport?] = []

        for (i, item) in plan.stops.enumerated() {
            let label = "stops[\(i)]"
            let placeID: UUID
            var stopID = UUID()
            if let id = item.stopID {
                guard existing != nil else { throw AgentError("\(label)：新建旅行不能使用 stopID") }
                guard let old = oldStops[id] else { throw AgentError("\(label)：stopID \(id) 不属于这次旅行") }
                guard seenStopIDs.insert(id).inserted else { throw AgentError("\(label)：stopID \(id) 重复") }
                if let given = item.placeID, given != old.placeID {
                    throw AgentError("\(label)：stopID 与 placeID 不一致；换地点请去掉 stopID")
                }
                stopID = id
                placeID = old.placeID
            } else if let id = item.placeID {
                guard places.contains(where: { $0.id == id }) else {
                    throw AgentError("\(label)：placeID \(id) 不存在")
                }
                placeID = id
            } else if let new = item.place {
                placeID = try resolve(new, in: &places, label: label, report: &report)
            } else {
                throw AgentError("\(label)：需要 stopID、placeID 或 place 之一")
            }

            let nights = item.nights ?? 1
            guard (0...Stop.maxNights).contains(nights) else {
                throw AgentError("\(label)：nights 应在 0–\(Stop.maxNights)")
            }
            if let mode = item.transportToNext?.mode, TransportMode(rawValue: mode) == nil {
                throw AgentError("\(label)：未知交通方式 \(mode)（可用：\(TransportMode.allCases.map(\.rawValue).joined(separator: " / "))）")
            }
            stops.append(Stop(id: stopID, placeID: placeID, nights: nights, notes: item.notes ?? ""))
            transports.append(item.transportToNext)
        }

        let stopIDs = Set(stops.map(\.id))
        trip.segments = (existing?.segments ?? []).filter {
            stopIDs.contains($0.fromStopID) && stopIDs.contains($0.toStopID)
        }
        for (i, pair) in zip(stops, stops.dropFirst()).enumerated() {
            let transport = transports[i]
            _ = trip.setSegment(from: pair.0.id, to: pair.1.id,
                                mode: transport?.mode.flatMap(TransportMode.init(rawValue:)), notes: transport?.notes ?? "")
        }

        if let existing {
            let removed = existing.stops.filter { !stopIDs.contains($0.id) }.count
            if removed > 0 { report.append("移出 \(removed) 站（地点本身保留）") }
        }
        trip.name = name
        trip.startDate = start
        trip.endDate = end
        trip.stops = stops
        trip.lodging = lodging
        data.places = places
        return (trip, report)
    }

    private static func resolve(_ new: PlanPlace, in places: inout [Place], label: String,
                                report: inout [String]) throws -> UUID {
        let name = new.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw AgentError("\(label)：place.name 不能为空") }
        guard (-90...90).contains(new.latitude), (-180...180).contains(new.longitude) else {
            throw AgentError("\(label)：坐标超出范围")
        }
        var country: String?
        if let given = new.countryCode?.nilIfEmpty {
            guard let code = PlaceGrouping.normalizedCountry(given) else {
                throw AgentError("\(label)：countryCode 应为 ISO 两位代码（如 GB、FR），收到 “\(given)”")
            }
            country = code
        }
        var region: String?
        if let given = new.region?.nilIfEmpty {
            guard country == PlaceGrouping.uk else {
                throw AgentError("\(label)：region 只用于英国（countryCode 为 GB）")
            }
            guard let normalized = PlaceGrouping.normalizedUKRegion(given, countryCode: country) else {
                throw AgentError("\(label)：region 应为 \(PlaceGrouping.ukRegions.joined(separator: " / "))，收到 “\(given)”")
            }
            region = normalized
        }
        if let same = places.first(where: {
            $0.name.caseInsensitiveCompare(name) == .orderedSame
                && Geo.distanceKm(lat1: $0.latitude, lon1: $0.longitude, lat2: new.latitude, lon2: new.longitude) <= reuseDistanceKm
        }) {
            report.append("复用已有地点“\(same.name)”")
            return same.id
        }
        let place = Place(name: name, address: new.address?.nilIfEmpty, latitude: new.latitude,
                          longitude: new.longitude, countryCode: country, region: region)
        places.append(place)
        report.append("新增地点“\(name)”")
        return place.id
    }

    static func checkKeys(_ json: Data) throws {
        guard let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any] else { return }
        func check(_ object: Any?, _ allowed: Set<String>, _ path: String) throws {
            guard let dict = object as? [String: Any] else { return }
            if let unknown = dict.keys.sorted().first(where: { !allowed.contains($0) }) {
                throw AgentError("\(path.isEmpty ? "" : path + "：")不支持字段 \(unknown)。旅行只有 name、startDate、endDate、stops、lodging；每站只有 stopID、placeID、place、nights、notes、transportToNext")
            }
        }
        try check(root, TripPlan.allowedKeys, "")
        for (i, stop) in (root["stops"] as? [Any] ?? []).enumerated() {
            try check(stop, PlanStop.allowedKeys, "stops[\(i)]")
            let dict = stop as? [String: Any]
            try check(dict?["place"], PlanPlace.allowedKeys, "stops[\(i)].place")
            try check(dict?["transportToNext"], PlanTransport.allowedKeys, "stops[\(i)].transportToNext")
        }
    }

    static func parseDay(_ text: String?, field: String, keeping old: Date? = nil) throws -> Date? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        if let old, TravelDay.format(old) == text { return old }
        guard let date = TravelDay.parse(text) else {
            throw AgentError("\(field)：日期应为 yyyy-MM-dd，收到 “\(text)”")
        }
        return date
    }
}

extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
